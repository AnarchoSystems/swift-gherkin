import Foundation

/// The main entry point for the native Swift Gherkin implementation.
public enum Gherkin {

    // MARK: - Error Types

    /// A located parse error with a message and source position.
    public struct ParseError: Error, Sendable {
        public let message: String
        public let line: Int
        public let column: Int

        init(_ message: String, line: Int, column: Int) {
            self.message = message
            self.line = line
            self.column = column
        }

        public var localizedDescription: String {
            return "(\(line):\(column)): \(message)"
        }
    }

    /// A collection of multiple parse errors accumulated during error-recovery parsing.
    public struct CompositeParseError: Error, Sendable {
        public let errors: [ParseError]

        public var localizedDescription: String {
            let msgs = errors.map { $0.localizedDescription }
            return (["Parser errors:"] + msgs).joined(separator: "\n")
        }
    }

    /// Raised when the requested Gherkin dialect is not found.
    public struct NoSuchLanguageError: Error, Sendable {
        public let language: String
        public var localizedDescription: String { "Language not supported: \(language)" }
    }

    /// Raised by AstBuilder when it encounters an unexpected internal state.
    public struct AstBuilderError: Error, Sendable {
        public let message: String
    }

    /// Raised when the source cannot be decoded as valid UTF-8.
    public struct InvalidUTF8Error: Error, Sendable {}

    /// General-purpose Gherkin error wrapping.
    public enum GherkinError: Error, Sendable {
        case invalidUTF8
        case missingGherkinDocument
        case noSuchLanguage(String)
        case parseError(ParseError)
        case compositeParseError(CompositeParseError)
        case astBuilderError(AstBuilderError)
    }

    // MARK: - Core location and shared types

    public struct Location: Codable, Equatable, Sendable {
        public var line: Int
        public var column: Int

        public init(line: Int, column: Int) {
            self.line = line
            self.column = column
        }

        enum CodingKeys: String, CodingKey { case column, line }

        public func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            // column = 0 means "unset" — omit it from JSON output (mirrors protobuf zero-value elision)
            if column != 0 {
                try container.encode(column, forKey: .column)
            }
            try container.encode(line, forKey: .line)
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            line = try container.decode(Int.self, forKey: .line)
            column = try container.decodeIfPresent(Int.self, forKey: .column) ?? 0
        }
    }

    public struct Comment: Codable, Equatable, Sendable {
        public var location: Location
        public var text: String

        enum CodingKeys: String, CodingKey { case location, text }
    }

    public struct TableCell: Codable, Equatable, Sendable {
        public var location: Location
        public var value: String
    }

    public struct TableRow: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var cells: [TableCell]
    }

    public struct DataTable: Codable, Equatable, Sendable {
        public var location: Location
        public var rows: [TableRow]
    }

    public struct DocString: Codable, Equatable, Sendable {
        public var location: Location
        public var content: String
        public var delimiter: String
        public var mediaType: String?

        enum CodingKeys: String, CodingKey { case location, content, delimiter, mediaType }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(location, forKey: .location)
            try c.encode(content, forKey: .content)
            try c.encode(delimiter, forKey: .delimiter)
            try c.encodeIfPresent(mediaType, forKey: .mediaType)
        }
    }

    public struct Tag: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var name: String
    }

    public enum StepArgument: Codable, Equatable, Sendable {
        case dataTable(DataTable)
        case docString(DocString)

        enum CodingKeys: String, CodingKey { case dataTable, docString }

        public var dataTable: DataTable? {
            if case .dataTable(let value) = self { return value }
            return nil
        }

        public var docString: DocString? {
            if case .docString(let value) = self { return value }
            return nil
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let dataTable = try c.decodeIfPresent(DataTable.self, forKey: .dataTable)
            let docString = try c.decodeIfPresent(DocString.self, forKey: .docString)

            switch (dataTable, docString) {
            case (.some(let dt), nil):
                self = .dataTable(dt)
            case (nil, .some(let ds)):
                self = .docString(ds)
            case (nil, nil):
                throw DecodingError.dataCorruptedError(
                    forKey: .dataTable,
                    in: c,
                    debugDescription: "Expected one of 'dataTable' or 'docString'.")
            case (.some, .some):
                throw DecodingError.dataCorruptedError(
                    forKey: .dataTable,
                    in: c,
                    debugDescription: "Expected only one of 'dataTable' or 'docString'.")
            }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .dataTable(let value):
                try c.encode(value, forKey: .dataTable)
            case .docString(let value):
                try c.encode(value, forKey: .docString)
            }
        }
    }

    public struct Step: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var keyword: String
        public var keywordType: String
        public var text: String
        public var argument: StepArgument?

        public var dataTable: DataTable? {
            get { argument?.dataTable }
            set {
                if let newValue {
                    argument = .dataTable(newValue)
                } else if case .dataTable? = argument {
                    argument = nil
                }
            }
        }

        public var docString: DocString? {
            get { argument?.docString }
            set {
                if let newValue {
                    argument = .docString(newValue)
                } else if case .docString? = argument {
                    argument = nil
                }
            }
        }

        public init(
            id: String,
            location: Location,
            keyword: String,
            keywordType: String,
            text: String,
            argument: StepArgument? = nil,
            dataTable: DataTable? = nil,
            docString: DocString? = nil
        ) {
            self.id = id
            self.location = location
            self.keyword = keyword
            self.keywordType = keywordType
            self.text = text
            if let argument {
                self.argument = argument
            } else {
                switch (dataTable, docString) {
                case (.some(let dt), nil):
                    self.argument = .dataTable(dt)
                case (nil, .some(let ds)):
                    self.argument = .docString(ds)
                case (nil, nil):
                    self.argument = nil
                case (.some(let dt), .some(_)):
                    self.argument = .dataTable(dt)
                }
            }
        }

        enum CodingKeys: String, CodingKey {
            case id, location, keyword, keywordType, text, dataTable, docString
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(String.self, forKey: .id)
            location = try c.decode(Location.self, forKey: .location)
            keyword = try c.decode(String.self, forKey: .keyword)
            keywordType = try c.decode(String.self, forKey: .keywordType)
            text = try c.decode(String.self, forKey: .text)
            let dataTable = try c.decodeIfPresent(DataTable.self, forKey: .dataTable)
            let docString = try c.decodeIfPresent(DocString.self, forKey: .docString)

            switch (dataTable, docString) {
            case (.some(let dt), nil):
                argument = .dataTable(dt)
            case (nil, .some(let ds)):
                argument = .docString(ds)
            case (nil, nil):
                argument = nil
            case (.some, .some):
                throw DecodingError.dataCorruptedError(
                    forKey: .dataTable,
                    in: c,
                    debugDescription: "Expected only one of 'dataTable' or 'docString'.")
            }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(id, forKey: .id)
            try c.encode(location, forKey: .location)
            try c.encode(keyword, forKey: .keyword)
            try c.encode(keywordType, forKey: .keywordType)
            try c.encode(text, forKey: .text)
            try c.encodeIfPresent(argument?.dataTable, forKey: .dataTable)
            try c.encodeIfPresent(argument?.docString, forKey: .docString)
        }
    }

    public struct Background: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var keyword: String
        public var name: String
        public var description: String
        public var steps: [Step]
    }

    public struct Examples: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var tags: [Tag]
        public var keyword: String
        public var name: String
        public var description: String
        public var tableHeader: TableRow?
        public var tableBody: [TableRow]

        enum CodingKeys: String, CodingKey {
            case id, location, tags, keyword, name, description, tableHeader, tableBody
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(id, forKey: .id)
            try c.encode(location, forKey: .location)
            try c.encode(tags, forKey: .tags)
            try c.encode(keyword, forKey: .keyword)
            try c.encode(name, forKey: .name)
            try c.encode(description, forKey: .description)
            try c.encodeIfPresent(tableHeader, forKey: .tableHeader)
            try c.encode(tableBody, forKey: .tableBody)
        }
    }

    public struct Scenario: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var tags: [Tag]
        public var keyword: String
        public var name: String
        public var description: String
        public var steps: [Step]
        public var examples: [Examples]
    }

    public enum FeatureChild: Codable, Equatable, Sendable {
        case background(Background)
        case scenario(Scenario)
        case rule(Rule)

        enum CodingKeys: String, CodingKey { case background, scenario, rule }

        public var background: Background? {
            if case .background(let value) = self { return value }
            return nil
        }

        public var scenario: Scenario? {
            if case .scenario(let value) = self { return value }
            return nil
        }

        public var rule: Rule? {
            if case .rule(let value) = self { return value }
            return nil
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let background = try c.decodeIfPresent(Background.self, forKey: .background)
            let scenario = try c.decodeIfPresent(Scenario.self, forKey: .scenario)
            let rule = try c.decodeIfPresent(Rule.self, forKey: .rule)

            let values = [background != nil, scenario != nil, rule != nil].filter { $0 }.count
            guard values == 1 else {
                throw DecodingError.dataCorruptedError(
                    forKey: .background,
                    in: c,
                    debugDescription: "Expected exactly one of 'background', 'scenario', or 'rule'."
                )
            }

            if let background {
                self = .background(background)
            } else if let scenario {
                self = .scenario(scenario)
            } else {
                self = .rule(rule!)
            }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .background(let value):
                try c.encode(value, forKey: .background)
            case .scenario(let value):
                try c.encode(value, forKey: .scenario)
            case .rule(let value):
                try c.encode(value, forKey: .rule)
            }
        }
    }

    public enum RuleChild: Codable, Equatable, Sendable {
        case background(Background)
        case scenario(Scenario)

        enum CodingKeys: String, CodingKey { case background, scenario }

        public var background: Background? {
            if case .background(let value) = self { return value }
            return nil
        }

        public var scenario: Scenario? {
            if case .scenario(let value) = self { return value }
            return nil
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let background = try c.decodeIfPresent(Background.self, forKey: .background)
            let scenario = try c.decodeIfPresent(Scenario.self, forKey: .scenario)

            switch (background, scenario) {
            case (.some(let bg), nil):
                self = .background(bg)
            case (nil, .some(let sc)):
                self = .scenario(sc)
            case (nil, nil), (.some, .some):
                throw DecodingError.dataCorruptedError(
                    forKey: .background,
                    in: c,
                    debugDescription: "Expected exactly one of 'background' or 'scenario'.")
            }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .background(let value):
                try c.encode(value, forKey: .background)
            case .scenario(let value):
                try c.encode(value, forKey: .scenario)
            }
        }
    }

    public struct Rule: Codable, Equatable, Sendable {
        public var id: String
        public var location: Location
        public var tags: [Tag]
        public var keyword: String
        public var name: String
        public var description: String
        public var children: [RuleChild]
    }

    public struct Feature: Codable, Equatable, Sendable {
        public var location: Location
        public var tags: [Tag]
        public var language: String
        public var keyword: String?
        public var name: String
        public var description: String
        public var children: [FeatureChild]

        enum CodingKeys: String, CodingKey {
            case location, tags, language, keyword, name, description, children
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(location, forKey: .location)
            try c.encode(tags, forKey: .tags)
            try c.encode(language, forKey: .language)
            try c.encodeIfPresent(keyword?.isEmpty == false ? keyword : nil, forKey: .keyword)
            try c.encode(name, forKey: .name)
            try c.encode(description, forKey: .description)
            try c.encode(children, forKey: .children)
        }
    }

    public struct GherkinDocument: Codable, Equatable, Sendable {
        public var feature: Feature?
        public var comments: [Comment]
        public var uri: String?

        enum CodingKeys: String, CodingKey { case feature, comments, uri }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encodeIfPresent(feature, forKey: .feature)
            try c.encode(comments, forKey: .comments)
            try c.encodeIfPresent(uri, forKey: .uri)
        }
    }

    // MARK: - Pickles

    public struct PickleTag: Codable, Equatable, Sendable {
        public var astNodeId: String
        public var name: String
    }

    public struct PickleTableCell: Codable, Equatable, Sendable {
        public var value: String
    }

    public struct PickleTableRow: Codable, Equatable, Sendable {
        public var cells: [PickleTableCell]
    }

    public struct PickleTable: Codable, Equatable, Sendable {
        public var rows: [PickleTableRow]
    }

    public struct PickleDocString: Codable, Equatable, Sendable {
        public var mediaType: String?
        public var content: String

        enum CodingKeys: String, CodingKey { case mediaType, content }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encodeIfPresent(mediaType, forKey: .mediaType)
            try c.encode(content, forKey: .content)
        }
    }

    public enum PickleStepArgument: Codable, Equatable, Sendable {
        case dataTable(PickleTable)
        case docString(PickleDocString)

        enum CodingKeys: String, CodingKey { case dataTable, docString }

        public var dataTable: PickleTable? {
            if case .dataTable(let value) = self { return value }
            return nil
        }

        public var docString: PickleDocString? {
            if case .docString(let value) = self { return value }
            return nil
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let dataTable = try c.decodeIfPresent(PickleTable.self, forKey: .dataTable)
            let docString = try c.decodeIfPresent(PickleDocString.self, forKey: .docString)

            switch (dataTable, docString) {
            case (.some(let dt), nil):
                self = .dataTable(dt)
            case (nil, .some(let ds)):
                self = .docString(ds)
            case (nil, nil), (.some, .some):
                throw DecodingError.dataCorruptedError(
                    forKey: .dataTable,
                    in: c,
                    debugDescription: "Expected exactly one of 'dataTable' or 'docString'.")
            }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .dataTable(let value):
                try c.encode(value, forKey: .dataTable)
            case .docString(let value):
                try c.encode(value, forKey: .docString)
            }
        }
    }

    public struct PickleStep: Codable, Equatable, Sendable {
        public var astNodeIds: [String]
        public var id: String
        public var text: String
        public var type: String
        public var argument: PickleStepArgument?

        enum CodingKeys: String, CodingKey { case astNodeIds, id, text, type = "type", argument }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(astNodeIds, forKey: .astNodeIds)
            try c.encode(id, forKey: .id)
            try c.encode(text, forKey: .text)
            try c.encode(type, forKey: .type)
            try c.encodeIfPresent(argument, forKey: .argument)
        }
    }

    public struct Pickle: Codable, Equatable, Sendable {
        public var astNodeIds: [String]
        public var id: String
        public var language: String
        public var location: Location
        public var name: String
        public var steps: [PickleStep]
        public var tags: [PickleTag]
        public var uri: String
    }

    // MARK: - Source

    public struct Source: Codable, Equatable, Sendable {
        public var data: String
        public var mediaType: String
        public var uri: String
    }

    public enum SourceMediaType: String, Codable, Sendable {
        case plain = "text/x.cucumber.gherkin+plain"
        case markdown = "text/x.cucumber.gherkin+markdown"

        public static func infer(from uri: String) -> SourceMediaType {
            uri.hasSuffix(".md") ? .markdown : .plain
        }
    }

    // MARK: - ParseError envelope

    public struct ParseErrorSource: Codable, Equatable, Sendable {
        public var location: Location
        public var uri: String
    }

    public struct ParseErrorEnvelope: Codable, Equatable, Sendable {
        public var message: String
        public var source: ParseErrorSource
    }

    // MARK: - Envelope

    public enum Envelope: Codable, Equatable, Sendable {
        case source(Source)
        case gherkinDocument(GherkinDocument)
        case pickle(Pickle)
        case parseError(ParseErrorEnvelope)

        public var source: Source? {
            if case .source(let value) = self { return value }
            return nil
        }

        public var gherkinDocument: GherkinDocument? {
            if case .gherkinDocument(let value) = self { return value }
            return nil
        }

        public var pickle: Pickle? {
            if case .pickle(let value) = self { return value }
            return nil
        }

        public var parseError: ParseErrorEnvelope? {
            if case .parseError(let value) = self { return value }
            return nil
        }

        enum CodingKeys: String, CodingKey { case source, gherkinDocument, pickle, parseError }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let source = try c.decodeIfPresent(Source.self, forKey: .source)
            let gherkinDocument = try c.decodeIfPresent(
                GherkinDocument.self, forKey: .gherkinDocument)
            let pickle = try c.decodeIfPresent(Pickle.self, forKey: .pickle)
            let parseError = try c.decodeIfPresent(ParseErrorEnvelope.self, forKey: .parseError)

            let values = [source != nil, gherkinDocument != nil, pickle != nil, parseError != nil]
                .filter { $0 }.count
            guard values == 1 else {
                throw DecodingError.dataCorruptedError(
                    forKey: .source,
                    in: c,
                    debugDescription: "Expected exactly one envelope payload.")
            }

            if let source {
                self = .source(source)
            } else if let gherkinDocument {
                self = .gherkinDocument(gherkinDocument)
            } else if let pickle {
                self = .pickle(pickle)
            } else {
                self = .parseError(parseError!)
            }
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case .source(let value):
                try c.encode(value, forKey: .source)
            case .gherkinDocument(let value):
                try c.encode(value, forKey: .gherkinDocument)
            case .pickle(let value):
                try c.encode(value, forKey: .pickle)
            case .parseError(let value):
                try c.encode(value, forKey: .parseError)
            }
        }
    }

    // MARK: - ID Generator

    public protocol IdGenerator: AnyObject {
        func next() -> String
    }

    public final class IncrementingIdGenerator: IdGenerator {
        private var counter = 0

        public init() {}

        public func next() -> String {
            let id = counter
            counter += 1
            return String(id)
        }

        public func reset() { counter = 0 }
    }

    // MARK: - Options

    public struct GenerateMessagesOptions {
        public var includeSource: Bool
        public var includeGherkinDocument: Bool
        public var includePickles: Bool
        public var idGenerator: any IdGenerator

        public init(
            includeSource: Bool = true,
            includeGherkinDocument: Bool = true,
            includePickles: Bool = true,
            idGenerator: any IdGenerator = IncrementingIdGenerator()
        ) {
            self.includeSource = includeSource
            self.includeGherkinDocument = includeGherkinDocument
            self.includePickles = includePickles
            self.idGenerator = idGenerator
        }
    }

    // MARK: - Message generation (primary API)

    /// Parse a feature source string and produce Cucumber message envelopes.
    public static func generateMessages(
        source: String,
        uri: String,
        options: GenerateMessagesOptions = .init()
    ) throws -> [Envelope] {
        let mediaType = SourceMediaType.infer(from: uri)
        let parser = Parser()
        var envelopes: [Envelope] = []

        if options.includeSource {
            envelopes.append(
                .source(
                    Source(
                        data: source,
                        mediaType: mediaType.rawValue,
                        uri: uri)))
        }

        guard options.includeGherkinDocument || options.includePickles else {
            return envelopes
        }

        do {
            var doc = try parser.parse(
                source: source, idGenerator: options.idGenerator,
                mediaType: mediaType)
            doc.uri = uri

            if options.includeGherkinDocument {
                envelopes.append(.gherkinDocument(doc))
            }

            if options.includePickles {
                let pickles = PickleCompiler(idGenerator: options.idGenerator)
                    .compile(document: doc, uri: uri)
                for pickle in pickles {
                    envelopes.append(.pickle(pickle))
                }
            }
        } catch let composite as CompositeParseError {
            for err in composite.errors {
                envelopes.append(makeParseErrorEnvelope(err, uri: uri))
            }
        } catch let single as ParseError {
            envelopes.append(makeParseErrorEnvelope(single, uri: uri))
        }

        return envelopes
    }

    /// Parse a file on disk and produce Cucumber message envelopes.
    public static func generateMessages(
        fileAtPath path: String,
        options: GenerateMessagesOptions = .init()
    ) throws -> [Envelope] {
        let source = try String(contentsOfFile: path, encoding: .utf8)
        return try generateMessages(source: source, uri: path, options: options)
    }

    // MARK: - Token output

    /// Tokenize a source string and return the formatted token output.
    public static func tokenize(source: String, uri: String) throws -> String {
        let mediaType = SourceMediaType.infer(from: uri)
        return tokenizeInternal(source: source, mediaType: mediaType)
    }

    /// Tokenize a file on disk.
    public static func tokenize(fileAtPath path: String) throws -> String {
        let source = try String(contentsOfFile: path, encoding: .utf8)
        return tokenizeInternal(source: source, mediaType: SourceMediaType.infer(from: path))
    }

    // MARK: - Internal

    private static func tokenizeInternal(source: String, mediaType: SourceMediaType) -> String {
        let matcher: TokenMatcher =
            mediaType == .markdown
            ? GherkinInMarkdownTokenMatcher() : TokenMatcher()
        let formatter = TokenFormatterBuilder()
        // Use the full parser state machine so that each token is classified
        // in the correct grammar context (mirrors Python's Parser(TokenFormatterBuilder()))
        let parser = Parser()
        _ = try? parser.parse(source: source, builder: formatter, matcher: matcher)
        return formatter.getResult()
    }

    static func makeParseErrorEnvelope(_ err: ParseError, uri: String) -> Envelope {
        // Match Go/Python format: "(line:col): message"
        let message = "(\(err.line):\(err.column)): \(err.message)"
        return .parseError(
            ParseErrorEnvelope(
                message: message,
                source: ParseErrorSource(
                    location: Location(line: err.line, column: err.column),
                    uri: uri)))
    }
}

// MARK: - Token formatter builder

final class TokenFormatterBuilder: GherkinBuilder {
    private var tokens: [Token] = []

    func reset() { tokens = [] }
    func build(token: Token) { tokens.append(token) }
    func startRule(ruleType: RuleType) throws {}
    func endRule(ruleType: RuleType) throws {}

    func getResult() -> String {
        tokens.map { formatToken($0) }.joined(separator: "\n") + "\n"
    }

    private func formatToken(_ token: Token) -> String {
        if token.isEOF { return "EOF" }
        let loc = "(\(token.location.line):\(token.location.column))"
        let typeName = token.matchedType.description
        let keywordPart: String
        if let kw = token.matchedKeyword, !kw.isEmpty {
            let kwType = token.matchedKeywordType ?? ""
            keywordPart = "(\(kwType))\(kw)"
        } else {
            keywordPart = ""
        }
        let textPart = token.matchedText ?? ""
        let itemsPart = token.matchedItems
            .map { "\($0.column):\($0.text)" }
            .joined(separator: ",")
        return "\(loc)\(typeName):\(keywordPart)/\(textPart)/\(itemsPart)"
    }
}

extension Gherkin.Pickle: CustomStringConvertible {
    public var description: String {
        name
    }
}
