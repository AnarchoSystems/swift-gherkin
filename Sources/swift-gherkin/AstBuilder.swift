import Foundation

// MARK: - Builder protocol

protocol GherkinBuilder: AnyObject {
    func reset()
    func build(token: Token)
    func startRule(ruleType: RuleType) throws
    func endRule(ruleType: RuleType) throws
}

// MARK: - RuleType

/// All rule types in the Gherkin grammar.
enum RuleType: Int {
    case none = 0
    case eof
    case empty
    case comment
    case tagLine
    case featureLine
    case ruleLine
    case backgroundLine
    case scenarioLine
    case examplesLine
    case stepLine
    case docStringSeparator
    case tableRow
    case language
    case other
    // composite rules
    case gherkinDocument
    case feature
    case featureHeader
    case rule
    case ruleHeader
    case background
    case scenarioDefinition
    case scenario
    case examplesDefinition
    case examples
    case examplesTable
    case step
    case stepArg
    case dataTable
    case docString
    case tags
    case descriptionHelper
    case description
}

// MARK: - AstBuilder

/// Builds a GherkinDocument from the token stream fed by the parser.
final class AstBuilder: GherkinBuilder {
    private var stack: [AstNode] = []
    private var comments: [Gherkin.Comment] = []
    private var newId: any Gherkin.IdGenerator

    init(idGenerator: any Gherkin.IdGenerator) {
        self.newId = idGenerator
        reset()
    }

    func reset() {
        comments = []
        stack = []
        push(AstNode(ruleType: .none))
    }

    private func push(_ node: AstNode) { stack.append(node) }
    private func pop() -> AstNode { stack.removeLast() }
    private var current: AstNode { stack.last! }

    // MARK: Builder protocol methods (called by the parser)

    func build(token: Token) {
        if token.matchedType == .comment {
            comments.append(
                Gherkin.Comment(
                    location: token.location,
                    text: token.matchedText ?? ""))
        } else {
            current.add(key: token.matchedType.rawValue, value: token)
        }
    }

    func startRule(ruleType: RuleType) {
        push(AstNode(ruleType: ruleType))
    }

    func endRule(ruleType: RuleType) throws {
        let node = pop()
        let transformed = try transformNode(node)
        current.add(key: ruleType.rawValue, value: transformed)
    }

    // MARK: Result

    func getGherkinDocument() -> Gherkin.GherkinDocument? {
        current.getSingle(key: RuleType.gherkinDocument.rawValue)
    }

    // MARK: Node transformation

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private func transformNode(_ node: AstNode) throws -> Any {
        switch node.ruleType {

        case .step:
            let stepTok: Token = node.getToken(tokenType: .stepLine)!
            var step = Gherkin.Step(
                id: newId.next(),
                location: stepTok.location,
                keyword: stepTok.matchedKeyword ?? "",
                keywordType: stepTok.matchedKeywordType ?? "Unknown",
                text: stepTok.matchedText ?? "",
                dataTable: nil,
                docString: nil)
            if let dt: Gherkin.DataTable = node.getSingle(key: RuleType.dataTable.rawValue) {
                step.dataTable = dt
            } else if let ds: Gherkin.DocString = node.getSingle(key: RuleType.docString.rawValue) {
                step.docString = ds
            }
            return step

        case .docString:
            let sepTok: Token = node.getToken(tokenType: .docStringSeparator)!
            let lineToks = node.getTokens(tokenType: .other)
            let content = lineToks.map { $0.matchedText ?? "" }.joined(separator: "\n")
            var ds = Gherkin.DocString(
                location: sepTok.location,
                content: content,
                delimiter: sepTok.matchedKeyword ?? "")
            if let mt = sepTok.matchedText, !mt.isEmpty { ds.mediaType = mt }
            return ds

        case .dataTable:
            let rows = try astTableRows(node)
            return Gherkin.DataTable(location: rows[0].location, rows: rows)

        case .background:
            let bgTok: Token = node.getToken(tokenType: .backgroundLine)!
            return Gherkin.Background(
                id: newId.next(),
                location: bgTok.location,
                keyword: bgTok.matchedKeyword ?? "",
                name: bgTok.matchedText ?? "",
                description: getDescription(node),
                steps: astSteps(node))

        case .scenarioDefinition:
            let scenarioNode: AstNode = node.getRuleNode(ruleType: .scenario)!
            let scenTok: Token = scenarioNode.getToken(tokenType: .scenarioLine)!
            let tags = astTags(node)
            return Gherkin.Scenario(
                id: newId.next(),
                location: scenTok.location,
                tags: tags,
                keyword: scenTok.matchedKeyword ?? "",
                name: scenTok.matchedText ?? "",
                description: getDescription(scenarioNode),
                steps: astSteps(scenarioNode),
                examples: astExamples(scenarioNode))

        case .examplesDefinition:
            let tags = astTags(node)
            let exNode: AstNode = node.getRuleNode(ruleType: .examples)!
            let exTok: Token = exNode.getToken(tokenType: .examplesLine)!
            var tableHeader: Gherkin.TableRow? = nil
            var tableBody: [Gherkin.TableRow] = []
            if let tableRows: [Gherkin.TableRow] = exNode.getSingle(
                key: RuleType.examplesTable.rawValue)
            {
                if !tableRows.isEmpty {
                    tableHeader = tableRows[0]
                    tableBody = Array(tableRows.dropFirst())
                }
            }
            return Gherkin.Examples(
                id: newId.next(),
                location: exTok.location,
                tags: tags,
                keyword: exTok.matchedKeyword ?? "",
                name: exTok.matchedText ?? "",
                description: getDescription(exNode),
                tableHeader: tableHeader,
                tableBody: tableBody)

        case .examplesTable:
            let rows = try astTableRows(node)
            return rows

        case .description:
            let lineToks = node.getTokens(tokenType: .other)
            var end = lineToks.count
            while end > 0
                && (lineToks[end - 1].matchedText ?? "").trimmingCharacters(in: .whitespaces)
                    .isEmpty
            {
                end -= 1
            }
            return lineToks[0..<end].map { $0.matchedText ?? "" }.joined(separator: "\n")

        case .feature:
            guard let header: AstNode = node.getRuleNode(ruleType: .featureHeader),
                let featTok: Token = header.getToken(tokenType: .featureLine)
            else { return Optional<Gherkin.Feature>.none as Any }

            let tags = astTags(header)
            var children: [Gherkin.FeatureChild] = []
            if let bg: Gherkin.Background = node.getSingle(key: RuleType.background.rawValue) {
                children.append(.background(bg))
            }
            let scenarios: [Gherkin.Scenario] = node.getItems(
                key: RuleType.scenarioDefinition.rawValue)
            for sc in scenarios { children.append(.scenario(sc)) }
            let rules: [Gherkin.Rule] = node.getItems(key: RuleType.rule.rawValue)
            for r in rules { children.append(.rule(r)) }

            return Gherkin.Feature(
                location: featTok.location,
                tags: tags,
                language: featTok.matchedGherkinDialect,
                keyword: featTok.matchedKeyword.flatMap { $0.isEmpty ? nil : $0 },
                name: featTok.matchedText ?? "",
                description: getDescription(header),
                children: children)

        case .rule:
            guard let header: AstNode = node.getRuleNode(ruleType: .ruleHeader),
                let ruleTok: Token = header.getToken(tokenType: .ruleLine)
            else { return Optional<Gherkin.Rule>.none as Any }

            let tags = astTags(header)
            var children: [Gherkin.RuleChild] = []
            if let bg: Gherkin.Background = node.getSingle(key: RuleType.background.rawValue) {
                children.append(.background(bg))
            }
            let scenarios: [Gherkin.Scenario] = node.getItems(
                key: RuleType.scenarioDefinition.rawValue)
            for sc in scenarios { children.append(.scenario(sc)) }

            return Gherkin.Rule(
                id: newId.next(),
                location: ruleTok.location,
                tags: tags,
                keyword: ruleTok.matchedKeyword ?? "",
                name: ruleTok.matchedText ?? "",
                description: getDescription(header),
                children: children)

        case .gherkinDocument:
            let feature: Gherkin.Feature? = node.getSingle(key: RuleType.feature.rawValue)
            return Gherkin.GherkinDocument(feature: feature, comments: comments)

        default:
            return node
        }
    }

    // MARK: Helpers

    private func getDescription(_ node: AstNode) -> String {
        node.getSingle(key: RuleType.description.rawValue) ?? ""
    }

    private func astTableRows(_ node: AstNode) throws -> [Gherkin.TableRow] {
        let tokens = node.getTokens(tokenType: .tableRow)
        var rows: [Gherkin.TableRow] = []
        for tok in tokens {
            let cells = tok.matchedItems.map { item in
                Gherkin.TableCell(
                    location: Gherkin.Location(line: tok.location.line, column: item.column),
                    value: item.text)
            }
            rows.append(Gherkin.TableRow(id: newId.next(), location: tok.location, cells: cells))
        }
        if rows.count > 1 {
            let cellCount = rows[0].cells.count
            for row in rows {
                if row.cells.count != cellCount {
                    throw Gherkin.ParseError(
                        "inconsistent cell count within the table",
                        line: row.location.line, column: row.location.column)
                }
            }
        }
        return rows
    }

    private func astSteps(_ node: AstNode) -> [Gherkin.Step] {
        node.getItems(key: RuleType.step.rawValue)
    }

    private func astExamples(_ node: AstNode) -> [Gherkin.Examples] {
        node.getItems(key: RuleType.examplesDefinition.rawValue)
    }

    private func astTags(_ node: AstNode) -> [Gherkin.Tag] {
        guard let tagsNode: AstNode = node.getRuleNode(ruleType: .tags) else { return [] }
        var tags: [Gherkin.Tag] = []
        for tok in tagsNode.getTokens(tokenType: .tagLine) {
            for item in tok.matchedItems {
                tags.append(
                    Gherkin.Tag(
                        id: newId.next(),
                        location: Gherkin.Location(line: tok.location.line, column: item.column),
                        name: item.text))
            }
        }
        return tags
    }
}
