// This file is generated from gherkin-swift.razor + gherkin.berp (when Berp is available).
// For this private fork it is manually maintained as a direct port of the Go implementation.
// Edit gherkin-swift.razor if you intend to regenerate via Berp.

import Foundation

// MARK: - Parser context

private final class ParseContext {
    let scanner: TokenScanner
    let matcher: TokenMatcher
    let builder: GherkinBuilder
    var queue: [Token] = []
    var errors: [Gherkin.ParseError] = []

    init(scanner: TokenScanner, matcher: TokenMatcher, builder: GherkinBuilder) {
        self.scanner = scanner
        self.matcher = matcher
        self.builder = builder
    }

    func scan() -> Token {
        if !queue.isEmpty { return queue.removeFirst() }
        return scanner.read()
    }

    func addError(_ e: Gherkin.ParseError) {
        // Deduplicate by full formatted error string including location
        // (mirrors Python/JS: "str(error)" includes the "(line:col): message" prefix)
        let key = "(\(e.line):\(e.column)): \(e.message)"
        guard !errors.contains(where: { "(\($0.line):\($0.column)): \($0.message)" == key }) else { return }
        errors.append(e)
    }

    // startRule never throws in practice (just pushes an AstNode), so we swallow.
    func startRule(_ r: RuleType) {
        do { try builder.startRule(ruleType: r) } catch { /* no-op */ }
    }
    // endRule can produce a ParseError (e.g. inconsistent cell count); collect it.
    func endRule(_ r: RuleType) {
        do {
            try builder.endRule(ruleType: r)
        } catch let pe as Gherkin.ParseError {
            addError(pe)
        } catch {
            /* ignore other errors */
        }
    }
    func build(_ t: Token) { builder.build(token: t) }
}

// MARK: - Lookahead helpers

private extension ParseContext {
    func lookahead0() -> Bool {
        var q: [Token] = []
        var match = false
        while true {
            let t = scan()
            q.append(t)
            // Use the actual matcher so markdown-style headers are recognized correctly
            var probe = Token(line: t.line, location: t.location)
            if matcher.matchScenarioLine(&probe) { match = true; break }
            // Only skip lines the actual matcher considers empty/comment/tag
            // (important: don't use raw `#` check which would swallow `## Rule:`)
            var skipE = Token(line: t.line, location: t.location)
            var skipC = Token(line: t.line, location: t.location)
            var skipT = Token(line: t.line, location: t.location)
            let canSkip = !t.isEOF && (
                matcher.matchEmpty(&skipE) ||
                matcher.matchComment(&skipC) ||
                matcher.matchTagLine(&skipT))
            if !canSkip { break }
            if t.isEOF { break }
        }
        queue.insert(contentsOf: q, at: 0)
        return match
    }

    func lookahead1() -> Bool {
        var q: [Token] = []
        var match = false
        while true {
            let t = scan()
            q.append(t)
            var probe = Token(line: t.line, location: t.location)
            if matcher.matchExamplesLine(&probe) { match = true; break }
            var skipE = Token(line: t.line, location: t.location)
            var skipC = Token(line: t.line, location: t.location)
            var skipT = Token(line: t.line, location: t.location)
            let canSkip = !t.isEOF && (
                matcher.matchEmpty(&skipE) ||
                matcher.matchComment(&skipC) ||
                matcher.matchTagLine(&skipT))
            if !canSkip { break }
            if t.isEOF { break }
        }
        queue.insert(contentsOf: q, at: 0)
        return match
    }

    // Helpers used by lookahead only (don't mutate token)
    func matchScenarioLine(_ t: Token) -> Bool {
        guard !t.isEOF, let line = t.line else { return false }
        for kw in matcher.dialect.scenarioKeywords + matcher.dialect.scenarioOutlineKeywords {
            if line.startsWithTitleKeyword(kw) { return true }
        }
        return false
    }
    func matchExamplesLine(_ t: Token) -> Bool {
        guard !t.isEOF, let line = t.line else { return false }
        for kw in matcher.dialect.examplesKeywords {
            if line.startsWithTitleKeyword(kw) { return true }
        }
        return false
    }
    func matchEmpty(_ t: Token) -> Bool {
        guard !t.isEOF, let line = t.line else { return false }
        return line.isEmpty
    }
    func matchComment(_ t: Token) -> Bool {
        guard !t.isEOF, let line = t.line else { return false }
        return line.startsWith("#")
    }
    func matchTagLine(_ t: Token) -> Bool {
        guard !t.isEOF, let line = t.line else { return false }
        return line.startsWith("@")
    }
}

// MARK: - Match wrappers

private extension ParseContext {
    func tryMatchEOF(_ t: Token) -> Token? {
        var token = t
        guard token.isEOF else { return nil }
        _ = matcher.matchEOF(&token)
        return token
    }
    func tryMatchEmpty(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchEmpty(&token) ? token : nil
    }
    func tryMatchComment(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchComment(&token) ? token : nil
    }
    func tryMatchTagLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        let result = matcher.matchTagLine(&token)
        if let err = matcher.consumeTagError() { addError(err) }
        return result ? token : nil
    }
    func tryMatchFeatureLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchFeatureLine(&token) ? token : nil
    }
    func tryMatchRuleLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchRuleLine(&token) ? token : nil
    }
    func tryMatchBackgroundLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchBackgroundLine(&token) ? token : nil
    }
    func tryMatchScenarioLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchScenarioLine(&token) ? token : nil
    }
    func tryMatchExamplesLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchExamplesLine(&token) ? token : nil
    }
    func tryMatchStepLine(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchStepLine(&token) ? token : nil
    }
    func tryMatchDocStringSeparator(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchDocStringSeparator(&token) ? token : nil
    }
    func tryMatchTableRow(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchTableRow(&token) ? token : nil
    }
    func tryMatchLanguage(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        let result = matcher.matchLanguage(&token)
        if let err = matcher.consumeLanguageError() { addError(err) }
        return result ? token : nil
    }
    func tryMatchOther(_ t: Token) -> Token? {
        var token = t
        guard !token.isEOF else { return nil }
        return matcher.matchOther(&token) ? token : nil
    }

    func unexpectedError(_ t: Token, expected: [String]) -> Gherkin.ParseError {
        if t.isEOF {
            return Gherkin.ParseError(
                "unexpected end of file, expected: \(expected.joined(separator: ", "))",
                line: t.location.line, column: 0)
        }
        let col = (t.line?.indent ?? 0) + 1
        let lineText = t.line?.lineText ?? ""
        return Gherkin.ParseError(
            "expected: \(expected.joined(separator: ", ")), got '\(lineText)'",
            line: t.location.line, column: col)
    }
}

// MARK: - Parser

/// State identifiers for the generated parser state machine.
///
/// The raw values must stay aligned with the generated transition table.
private enum ParserState: Int {
    // Feature-level states (0-17)
    case start = 0
    case afterLanguage
    case inFeatureHeaderTags
    case afterFeatureLine
    case inFeatureDescription
    case afterFeatureBackgroundLine
    case inFeatureBackgroundDescription
    case inFeatureBackgroundStep
    case inFeatureBackgroundStepDataTable
    case inFeatureScenarioDefinitionTags
    case afterFeatureScenarioLine
    case inFeatureScenarioDescription
    case inFeatureScenarioStep
    case inFeatureScenarioStepDataTable
    case inFeatureExamplesDefinitionTags
    case afterFeatureExamplesLine
    case inFeatureExamplesDescription
    case inFeatureExamplesTable

    // Rule-level states (18-34)
    case inRuleHeaderTags
    case afterRuleLine
    case inRuleDescription
    case afterRuleBackgroundLine
    case inRuleBackgroundDescription
    case inRuleBackgroundStep
    case inRuleBackgroundStepDataTable
    case inRuleScenarioDefinitionTags
    case afterRuleScenarioLine
    case inRuleScenarioDescription
    case inRuleScenarioStep
    case inRuleScenarioStepDataTable
    case inRuleExamplesDefinitionTags
    case afterRuleExamplesLine
    case inRuleExamplesDescription
    case inRuleExamplesTable
    case accept

    // DocString states (35-42)
    case inRuleScenarioDocString
    case afterRuleScenarioDocString
    case inRuleBackgroundDocString
    case afterRuleBackgroundDocString
    case inFeatureScenarioDocString
    case afterFeatureScenarioDocString
    case inFeatureBackgroundDocString
    case afterFeatureBackgroundDocString
}

/// The main Gherkin parser. Drives the state machine using the scanner and matcher.
public final class Parser {
    public var stopAtFirstError = false

    public init() {}

    public func parse(
        source: String,
        idGenerator: any Gherkin.IdGenerator = Gherkin.IncrementingIdGenerator(),
        mediaType: Gherkin.SourceMediaType = .plain
    ) throws -> Gherkin.GherkinDocument {
        let builder = AstBuilder(idGenerator: idGenerator)
        let matcher: TokenMatcher = mediaType == .markdown
            ? GherkinInMarkdownTokenMatcher() : TokenMatcher()
        return try parse(source: source, builder: builder, matcher: matcher)
    }

    func parse(source: String, builder: GherkinBuilder, matcher: TokenMatcher) throws -> Gherkin.GherkinDocument {
        let scanner = TokenScanner(source: source)
        builder.reset()
        matcher.reset()
        let ctx = ParseContext(scanner: scanner, matcher: matcher, builder: builder)
        ctx.startRule(.gherkinDocument)
        var state: ParserState = .start
        while true {
            let token = ctx.scan()
            state = try matchToken(state: state, token: token, ctx: ctx)
            if token.isEOF { break }
        }
        ctx.endRule(.gherkinDocument)

        if !ctx.errors.isEmpty {
            if stopAtFirstError { throw ctx.errors[0] }
            throw Gherkin.CompositeParseError(errors: ctx.errors)
        }
        guard let astBuilder = builder as? AstBuilder,
              let doc = astBuilder.getGherkinDocument() else {
            throw Gherkin.GherkinError.missingGherkinDocument
        }
        return doc
    }

    private func matchToken(state: ParserState, token: Token, ctx: ParseContext) throws -> ParserState {
        switch state {
        case .start: return try matchFromStart(token, ctx: ctx)
        case .afterLanguage: return try matchAfterLanguage(token, ctx: ctx)
        case .inFeatureHeaderTags: return try matchInFeatureHeaderTags(token, ctx: ctx)
        case .afterFeatureLine: return try matchAfterFeatureLine(token, ctx: ctx)
        case .inFeatureDescription: return try matchInFeatureDescription(token, ctx: ctx)
        case .afterFeatureBackgroundLine: return try matchAfterFeatureBackgroundLine(token, ctx: ctx)
        case .inFeatureBackgroundDescription: return try matchInFeatureBackgroundDescription(token, ctx: ctx)
        case .inFeatureBackgroundStep: return try matchInFeatureBackgroundStep(token, ctx: ctx)
        case .inFeatureBackgroundStepDataTable: return try matchInFeatureBackgroundStepDataTable(token, ctx: ctx)
        case .inFeatureScenarioDefinitionTags: return try matchInFeatureScenarioDefinitionTags(token, ctx: ctx)
        case .afterFeatureScenarioLine: return try matchAfterFeatureScenarioLine(token, ctx: ctx)
        case .inFeatureScenarioDescription: return try matchInFeatureScenarioDescription(token, ctx: ctx)
        case .inFeatureScenarioStep: return try matchInFeatureScenarioStep(token, ctx: ctx)
        case .inFeatureScenarioStepDataTable: return try matchInFeatureScenarioStepDataTable(token, ctx: ctx)
        case .inFeatureExamplesDefinitionTags: return try matchInFeatureExamplesDefinitionTags(token, ctx: ctx)
        case .afterFeatureExamplesLine: return try matchAfterFeatureExamplesLine(token, ctx: ctx)
        case .inFeatureExamplesDescription: return try matchInFeatureExamplesDescription(token, ctx: ctx)
        case .inFeatureExamplesTable: return try matchInFeatureExamplesTable(token, ctx: ctx)
        case .inRuleHeaderTags: return try matchInRuleHeaderTags(token, ctx: ctx)
        case .afterRuleLine: return try matchAfterRuleLine(token, ctx: ctx)
        case .inRuleDescription: return try matchInRuleDescription(token, ctx: ctx)
        case .afterRuleBackgroundLine: return try matchAfterRuleBackgroundLine(token, ctx: ctx)
        case .inRuleBackgroundDescription: return try matchInRuleBackgroundDescription(token, ctx: ctx)
        case .inRuleBackgroundStep: return try matchInRuleBackgroundStep(token, ctx: ctx)
        case .inRuleBackgroundStepDataTable: return try matchInRuleBackgroundStepDataTable(token, ctx: ctx)
        case .inRuleScenarioDefinitionTags: return try matchInRuleScenarioDefinitionTags(token, ctx: ctx)
        case .afterRuleScenarioLine: return try matchAfterRuleScenarioLine(token, ctx: ctx)
        case .inRuleScenarioDescription: return try matchInRuleScenarioDescription(token, ctx: ctx)
        case .inRuleScenarioStep: return try matchInRuleScenarioStep(token, ctx: ctx)
        case .inRuleScenarioStepDataTable: return try matchInRuleScenarioStepDataTable(token, ctx: ctx)
        case .inRuleExamplesDefinitionTags: return try matchInRuleExamplesDefinitionTags(token, ctx: ctx)
        case .afterRuleExamplesLine: return try matchAfterRuleExamplesLine(token, ctx: ctx)
        case .inRuleExamplesDescription: return try matchInRuleExamplesDescription(token, ctx: ctx)
        case .inRuleExamplesTable: return try matchInRuleExamplesTable(token, ctx: ctx)
        case .accept: return .accept
        case .inRuleScenarioDocString: return try matchInRuleScenarioDocString(token, ctx: ctx)
        case .afterRuleScenarioDocString: return try matchAfterRuleScenarioDocString(token, ctx: ctx)
        case .inRuleBackgroundDocString: return try matchInRuleBackgroundDocString(token, ctx: ctx)
        case .afterRuleBackgroundDocString: return try matchAfterRuleBackgroundDocString(token, ctx: ctx)
        case .inFeatureScenarioDocString: return try matchInFeatureScenarioDocString(token, ctx: ctx)
        case .afterFeatureScenarioDocString: return try matchAfterFeatureScenarioDocString(token, ctx: ctx)
        case .inFeatureBackgroundDocString: return try matchInFeatureBackgroundDocString(token, ctx: ctx)
        case .afterFeatureBackgroundDocString: return try matchAfterFeatureBackgroundDocString(token, ctx: ctx)
        }
    }

    // MARK: State 0 - Start

    private func matchFromStart(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) { ctx.build(tok); return .accept }
        if let tok = ctx.tryMatchLanguage(t) {
            ctx.startRule(.feature); ctx.startRule(.featureHeader)
            ctx.build(tok); return .afterLanguage
        }
        if let tok = ctx.tryMatchTagLine(t) {
            ctx.startRule(.feature); ctx.startRule(.featureHeader)
            ctx.startRule(.tags); ctx.build(tok); return .inFeatureHeaderTags
        }
        if let tok = ctx.tryMatchFeatureLine(t) {
            ctx.startRule(.feature); ctx.startRule(.featureHeader)
            ctx.build(tok); return .afterFeatureLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .start }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .start }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Language","#TagLine","#FeatureLine","#Comment","#Empty"])
        ctx.addError(err); return .start
    }

    // MARK: State 1 - after Language

    private func matchAfterLanguage(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) {
            ctx.startRule(.tags); ctx.build(tok); return .inFeatureHeaderTags
        }
        if let tok = ctx.tryMatchFeatureLine(t) { ctx.build(tok); return .afterFeatureLine }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .afterLanguage }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterLanguage }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#FeatureLine","#Comment","#Empty"])
        ctx.addError(err); return .afterLanguage
    }

    // MARK: State 2 - in Tags (feature header)

    private func matchInFeatureHeaderTags(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) { ctx.build(tok); return .inFeatureHeaderTags }
        if let tok = ctx.tryMatchFeatureLine(t) {
            ctx.endRule(.tags); ctx.build(tok); return .afterFeatureLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureHeaderTags }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureHeaderTags }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#FeatureLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureHeaderTags
    }

    // MARK: State 3 - after FeatureLine

    private func matchAfterFeatureLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.featureHeader); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterFeatureLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureDescription
        }
        if let tok = ctx.tryMatchBackgroundLine(t) {
            ctx.endRule(.featureHeader); ctx.startRule(.background)
            ctx.build(tok); return .afterFeatureBackgroundLine
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.featureHeader); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.featureHeader); ctx.startRule(.rule)
                ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.featureHeader); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.featureHeader); ctx.startRule(.rule)
            ctx.startRule(.ruleHeader); ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#BackgroundLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterFeatureLine
    }

    // MARK: State 4 - in Description (feature header)

    private func matchInFeatureDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.featureHeader)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureDescription }
        if let tok = ctx.tryMatchBackgroundLine(t) {
            ctx.endRule(.description); ctx.endRule(.featureHeader)
            ctx.startRule(.background); ctx.build(tok); return .afterFeatureBackgroundLine
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.featureHeader)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.featureHeader)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.featureHeader)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.featureHeader)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inFeatureDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#BackgroundLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inFeatureDescription
    }

    // MARK: State 5 - after BackgroundLine (feature level)

    private func matchAfterFeatureBackgroundLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.background); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterFeatureBackgroundLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureBackgroundDescription
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.startRule(.step); ctx.build(tok); return .inFeatureBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.background); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.background); ctx.startRule(.rule)
                ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.background); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.background); ctx.startRule(.rule)
            ctx.startRule(.ruleHeader); ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureBackgroundDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterFeatureBackgroundLine
    }

    // MARK: State 6 - in Description (background)

    private func matchInFeatureBackgroundDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.background); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureBackgroundDescription }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.description); ctx.startRule(.step)
            ctx.build(tok); return .inFeatureBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.background)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.background)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inFeatureBackgroundDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inFeatureBackgroundDescription
    }

    // MARK: State 7 - in Step (feature background)

    private func matchInFeatureBackgroundStep(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.startRule(.dataTable); ctx.build(tok); return .inFeatureBackgroundStepDataTable
        }
        if let tok = ctx.tryMatchDocStringSeparator(t) {
            ctx.startRule(.docString); ctx.build(tok); return .inFeatureBackgroundDocString
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.step); ctx.startRule(.step); ctx.build(tok); return .inFeatureBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.step); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.step); ctx.endRule(.background)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureBackgroundStep }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureBackgroundStep }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#DocStringSeparator","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureBackgroundStep
    }

    // MARK: State 8 - in DataTable (feature background step)

    private func matchInFeatureBackgroundStepDataTable(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.endRule(.background); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) { ctx.build(tok); return .inFeatureBackgroundStepDataTable }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inFeatureBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureBackgroundStepDataTable }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureBackgroundStepDataTable }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureBackgroundStepDataTable
    }

    // MARK: State 9 - in Tags (scenario definition)

    private func matchInFeatureScenarioDefinitionTags(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) { ctx.build(tok); return .inFeatureScenarioDefinitionTags }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.tags); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureScenarioDefinitionTags }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureScenarioDefinitionTags }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#ScenarioLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureScenarioDefinitionTags
    }

    // MARK: State 10 - after ScenarioLine (feature)

    private func matchAfterFeatureScenarioLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterFeatureScenarioLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureScenarioDescription
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.startRule(.step); ctx.build(tok); return .inFeatureScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureScenarioDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterFeatureScenarioLine
    }

    // MARK: State 11 - in Description (scenario)

    private func matchInFeatureScenarioDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureScenarioDescription }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.description); ctx.startRule(.step)
            ctx.build(tok); return .inFeatureScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.startRule(.examplesDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.description); ctx.startRule(.examplesDefinition)
            ctx.startRule(.examples); ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inFeatureScenarioDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inFeatureScenarioDescription
    }

    // MARK: State 12 - in Step (scenario, feature)

    private func matchInFeatureScenarioStep(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.startRule(.dataTable); ctx.build(tok); return .inFeatureScenarioStepDataTable
        }
        if let tok = ctx.tryMatchDocStringSeparator(t) {
            ctx.startRule(.docString); ctx.build(tok); return .inFeatureScenarioDocString
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.step); ctx.startRule(.step); ctx.build(tok); return .inFeatureScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.step); ctx.startRule(.examplesDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.step); ctx.startRule(.examplesDefinition)
            ctx.startRule(.examples); ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureScenarioStep }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureScenarioStep }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#DocStringSeparator","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureScenarioStep
    }

    // MARK: State 13 - in DataTable (scenario step)

    private func matchInFeatureScenarioStepDataTable(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) { ctx.build(tok); return .inFeatureScenarioStepDataTable }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inFeatureScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.dataTable); ctx.endRule(.step)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
                    ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
                ctx.endRule(.scenarioDefinition); ctx.startRule(.rule)
                ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.startRule(.rule)
            ctx.startRule(.ruleHeader); ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureScenarioStepDataTable }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureScenarioStepDataTable }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureScenarioStepDataTable
    }

    // MARK: State 14 - in Tags (examples definition)

    private func matchInFeatureExamplesDefinitionTags(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) { ctx.build(tok); return .inFeatureExamplesDefinitionTags }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.tags); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureExamplesDefinitionTags }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureExamplesDefinitionTags }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#ExamplesLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureExamplesDefinitionTags
    }

    // MARK: State 15 - after ExamplesLine (scenario, feature)

    private func matchAfterFeatureExamplesLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterFeatureExamplesLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureExamplesDescription
        }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.startRule(.examplesTable); ctx.build(tok); return .inFeatureExamplesTable
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inFeatureExamplesDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#TableRow","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterFeatureExamplesLine
    }

    // MARK: State 16 - in Description (examples, feature)

    private func matchInFeatureExamplesDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureExamplesDescription }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.endRule(.description); ctx.startRule(.examplesTable)
            ctx.build(tok); return .inFeatureExamplesTable
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inFeatureExamplesDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#TableRow","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inFeatureExamplesDescription
    }

    // MARK: State 17 - in ExamplesTable

    private func matchInFeatureExamplesTable(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) { ctx.build(tok); return .inFeatureExamplesTable }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inFeatureExamplesTable }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inFeatureExamplesTable }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inFeatureExamplesTable
    }

    // MARK: State 18 - in Tags (rule header)

    private func matchInRuleHeaderTags(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) { ctx.build(tok); return .inRuleHeaderTags }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.tags); ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleHeaderTags }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleHeaderTags }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleHeaderTags
    }

    // MARK: State 19 - after RuleLine

    private func matchAfterRuleLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.ruleHeader); ctx.endRule(.rule)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterRuleLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleDescription
        }
        if let tok = ctx.tryMatchBackgroundLine(t) {
            ctx.endRule(.ruleHeader); ctx.startRule(.background)
            ctx.build(tok); return .afterRuleBackgroundLine
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.ruleHeader); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.ruleHeader); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.ruleHeader); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.ruleHeader); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#BackgroundLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterRuleLine
    }

    // MARK: State 20 - in Description (rule header)

    private func matchInRuleDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.ruleHeader)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleDescription }
        if let tok = ctx.tryMatchBackgroundLine(t) {
            ctx.endRule(.description); ctx.endRule(.ruleHeader)
            ctx.startRule(.background); ctx.build(tok); return .afterRuleBackgroundLine
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.ruleHeader)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.ruleHeader); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.ruleHeader)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.ruleHeader); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inRuleDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#BackgroundLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inRuleDescription
    }

    // MARK: State 21 - after BackgroundLine (rule)

    private func matchAfterRuleBackgroundLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.background); ctx.endRule(.rule)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterRuleBackgroundLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleBackgroundDescription
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.startRule(.step); ctx.build(tok); return .inRuleBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.background); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.background); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.background); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.background); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleBackgroundDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterRuleBackgroundLine
    }

    // MARK: State 22 - in Description (rule background)

    private func matchInRuleBackgroundDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.background)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleBackgroundDescription }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.description); ctx.startRule(.step)
            ctx.build(tok); return .inRuleBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.background); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.background); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inRuleBackgroundDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inRuleBackgroundDescription
    }

    // MARK: State 23 - in Step (rule background)

    private func matchInRuleBackgroundStep(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.step); ctx.endRule(.background)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.startRule(.dataTable); ctx.build(tok); return .inRuleBackgroundStepDataTable
        }
        if let tok = ctx.tryMatchDocStringSeparator(t) {
            ctx.startRule(.docString); ctx.build(tok); return .inRuleBackgroundDocString
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.step); ctx.startRule(.step); ctx.build(tok); return .inRuleBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.step); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleBackgroundStep }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleBackgroundStep }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#DocStringSeparator","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleBackgroundStep
    }

    // MARK: State 24 - in DataTable (rule background step)

    private func matchInRuleBackgroundStepDataTable(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) { ctx.build(tok); return .inRuleBackgroundStepDataTable }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inRuleBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleBackgroundStepDataTable }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleBackgroundStepDataTable }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleBackgroundStepDataTable
    }

    // MARK: State 25 - in Tags (rule scenario definition)

    private func matchInRuleScenarioDefinitionTags(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) { ctx.build(tok); return .inRuleScenarioDefinitionTags }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.tags); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleScenarioDefinitionTags }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleScenarioDefinitionTags }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#ScenarioLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleScenarioDefinitionTags
    }

    // MARK: State 26 - after ScenarioLine (rule)

    private func matchAfterRuleScenarioLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterRuleScenarioLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleScenarioDescription
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.startRule(.step); ctx.build(tok); return .inRuleScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleScenarioDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterRuleScenarioLine
    }

    // MARK: State 27 - in Description (rule scenario)

    private func matchInRuleScenarioDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleScenarioDescription }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.description); ctx.startRule(.step)
            ctx.build(tok); return .inRuleScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.startRule(.examplesDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.description); ctx.startRule(.examplesDefinition)
            ctx.startRule(.examples); ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inRuleScenarioDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inRuleScenarioDescription
    }

    // MARK: State 28 - in Step (rule scenario)

    private func matchInRuleScenarioStep(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.startRule(.dataTable); ctx.build(tok); return .inRuleScenarioStepDataTable
        }
        if let tok = ctx.tryMatchDocStringSeparator(t) {
            ctx.startRule(.docString); ctx.build(tok); return .inRuleScenarioDocString
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.step); ctx.startRule(.step); ctx.build(tok); return .inRuleScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.step); ctx.startRule(.examplesDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.step); ctx.startRule(.examplesDefinition)
            ctx.startRule(.examples); ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.step); ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleScenarioStep }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleScenarioStep }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#DocStringSeparator","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleScenarioStep
    }

    // MARK: State 29 - in DataTable (rule scenario step)

    private func matchInRuleScenarioStepDataTable(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) { ctx.build(tok); return .inRuleScenarioStepDataTable }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inRuleScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.dataTable); ctx.endRule(.step)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
                    ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
                ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.dataTable); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleScenarioStepDataTable }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleScenarioStepDataTable }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleScenarioStepDataTable
    }

    // MARK: State 30 - in Tags (rule examples definition)

    private func matchInRuleExamplesDefinitionTags(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchTagLine(t) { ctx.build(tok); return .inRuleExamplesDefinitionTags }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.tags); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleExamplesDefinitionTags }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleExamplesDefinitionTags }
        let err = ctx.unexpectedError(t, expected: ["#TagLine","#ExamplesLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleExamplesDefinitionTags
    }

    // MARK: State 31 - after ExamplesLine (rule scenario)

    private func matchAfterRuleExamplesLine(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterRuleExamplesLine }
        if let tok = ctx.tryMatchComment(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleExamplesDescription
        }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.startRule(.examplesTable); ctx.build(tok); return .inRuleExamplesTable
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) {
            ctx.startRule(.description); ctx.build(tok); return .inRuleExamplesDescription
        }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Empty","#Comment","#TableRow","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .afterRuleExamplesLine
    }

    // MARK: State 32 - in Description (rule examples)

    private func matchInRuleExamplesDescription(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleExamplesDescription }
        if let tok = ctx.tryMatchTableRow(t) {
            ctx.endRule(.description); ctx.startRule(.examplesTable)
            ctx.build(tok); return .inRuleExamplesTable
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.description); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inRuleExamplesDescription }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#Comment","#TableRow","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Other"])
        ctx.addError(err); return .inRuleExamplesDescription
    }

    // MARK: State 33 - in ExamplesTable (rule scenario)

    private func matchInRuleExamplesTable(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchTableRow(t) { ctx.build(tok); return .inRuleExamplesTable }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                    ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
                ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.examplesTable); ctx.endRule(.examples); ctx.endRule(.examplesDefinition)
            ctx.endRule(.scenario); ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .inRuleExamplesTable }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .inRuleExamplesTable }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#TableRow","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .inRuleExamplesTable
    }

    // MARK: DocString states 35-42

    private func matchInRuleScenarioDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchDocStringSeparator(t) { ctx.build(tok); return .afterRuleScenarioDocString }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inRuleScenarioDocString }
        let err = ctx.unexpectedError(t, expected: ["#DocStringSeparator","#Other"])
        ctx.addError(err); return .inRuleScenarioDocString
    }

    private func matchAfterRuleScenarioDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inRuleScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.docString); ctx.endRule(.step)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
                    ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
                ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterRuleExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .afterRuleScenarioDocString }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterRuleScenarioDocString }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .afterRuleScenarioDocString
    }

    private func matchInRuleBackgroundDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchDocStringSeparator(t) { ctx.build(tok); return .afterRuleBackgroundDocString }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inRuleBackgroundDocString }
        let err = ctx.unexpectedError(t, expected: ["#DocStringSeparator","#Other"])
        ctx.addError(err); return .inRuleBackgroundDocString
    }

    private func matchAfterRuleBackgroundDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
            ctx.endRule(.rule); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inRuleBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inRuleScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.rule)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterRuleScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background); ctx.endRule(.rule)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .afterRuleBackgroundDocString }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterRuleBackgroundDocString }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .afterRuleBackgroundDocString
    }

    private func matchInFeatureScenarioDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchDocStringSeparator(t) { ctx.build(tok); return .afterFeatureScenarioDocString }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inFeatureScenarioDocString }
        let err = ctx.unexpectedError(t, expected: ["#DocStringSeparator","#Other"])
        ctx.addError(err); return .inFeatureScenarioDocString
    }

    private func matchAfterFeatureScenarioDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.endRule(.feature)
            ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inFeatureScenarioStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead1() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.docString); ctx.endRule(.step)
                    ctx.startRule(.examplesDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureExamplesDefinitionTags
                }
            }
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
                    ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
                    ctx.startRule(.tags); ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
                ctx.endRule(.scenarioDefinition); ctx.startRule(.rule)
                ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchExamplesLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step)
            ctx.startRule(.examplesDefinition); ctx.startRule(.examples)
            ctx.build(tok); return .afterFeatureExamplesLine
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.startRule(.scenarioDefinition)
            ctx.startRule(.scenario); ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.scenario)
            ctx.endRule(.scenarioDefinition); ctx.startRule(.rule)
            ctx.startRule(.ruleHeader); ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .afterFeatureScenarioDocString }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterFeatureScenarioDocString }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#StepLine","#TagLine","#ExamplesLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .afterFeatureScenarioDocString
    }

    private func matchInFeatureBackgroundDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchDocStringSeparator(t) { ctx.build(tok); return .afterFeatureBackgroundDocString }
        if let tok = ctx.tryMatchOther(t) { ctx.build(tok); return .inFeatureBackgroundDocString }
        let err = ctx.unexpectedError(t, expected: ["#DocStringSeparator","#Other"])
        ctx.addError(err); return .inFeatureBackgroundDocString
    }

    private func matchAfterFeatureBackgroundDocString(_ t: Token, ctx: ParseContext) throws -> ParserState {
        if let tok = ctx.tryMatchEOF(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
            ctx.endRule(.feature); ctx.build(tok); return .accept
        }
        if let tok = ctx.tryMatchStepLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step)
            ctx.startRule(.step); ctx.build(tok); return .inFeatureBackgroundStep
        }
        if ctx.tryMatchTagLine(t) != nil {
            if ctx.lookahead0() {
                if let tok = ctx.tryMatchTagLine(t) {
                    ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
                    ctx.startRule(.scenarioDefinition); ctx.startRule(.tags)
                    ctx.build(tok); return .inFeatureScenarioDefinitionTags
                }
            }
            if let tok = ctx.tryMatchTagLine(t) {
                ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
                ctx.startRule(.rule); ctx.startRule(.ruleHeader); ctx.startRule(.tags)
                ctx.build(tok); return .inRuleHeaderTags
            }
        }
        if let tok = ctx.tryMatchScenarioLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.scenarioDefinition); ctx.startRule(.scenario)
            ctx.build(tok); return .afterFeatureScenarioLine
        }
        if let tok = ctx.tryMatchRuleLine(t) {
            ctx.endRule(.docString); ctx.endRule(.step); ctx.endRule(.background)
            ctx.startRule(.rule); ctx.startRule(.ruleHeader)
            ctx.build(tok); return .afterRuleLine
        }
        if let tok = ctx.tryMatchComment(t) { ctx.build(tok); return .afterFeatureBackgroundDocString }
        if let tok = ctx.tryMatchEmpty(t) { ctx.build(tok); return .afterFeatureBackgroundDocString }
        let err = ctx.unexpectedError(t, expected: ["#EOF","#StepLine","#TagLine","#ScenarioLine","#RuleLine","#Comment","#Empty"])
        ctx.addError(err); return .afterFeatureBackgroundDocString
    }
}
