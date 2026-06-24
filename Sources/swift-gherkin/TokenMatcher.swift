import Foundation

// MARK: - Classic Token Matcher

/// Matches tokens against Gherkin keywords using the current dialect.
/// Handles `# language:` headers to switch dialects dynamically.
class TokenMatcher {
    private var defaultDialectName: String
    private(set) var dialectName: String
    private(set) var dialect: Dialect
    var activeDocStringSeparator: String? = nil
    var indentToRemove: Int = 0
    /// Stores the most recent language error for the parser to consume.
    private(set) var languageError: Gherkin.ParseError? = nil
    /// Stores the most recent tag whitespace error for the parser to consume.
    private(set) var tagError: Gherkin.ParseError? = nil

    /// Consume and return the pending language error, clearing it.
    func consumeLanguageError() -> Gherkin.ParseError? {
        let err = languageError
        languageError = nil
        return err
    }

    /// Consume and return the pending tag error, clearing it.
    func consumeTagError() -> Gherkin.ParseError? {
        let err = tagError
        tagError = nil
        return err
    }

    private static let languagePattern = try! NSRegularExpression(
        pattern: #"^\s*#\s*language\s*:\s*([a-zA-Z\-_]+)\s*$"#)
    private static let commentDelimiterPattern = try! NSRegularExpression(
        pattern: #"\s+#"#)

    init(defaultDialect: String = "en") {
        self.defaultDialectName = defaultDialect
        self.dialectName = defaultDialect
        self.dialect = Dialect.dialect(forLanguage: defaultDialect)
            ?? Dialect.defaultDialect
    }

    func reset() {
        indentToRemove = 0
        activeDocStringSeparator = nil
        languageError = nil
        tagError = nil
        if dialectName != defaultDialectName {
            setDialect(defaultDialectName)
        }
    }

    private func setDialect(_ name: String, location: Gherkin.Location? = nil) {
        if let d = Dialect.dialect(forLanguage: name) {
            dialectName = name
            dialect = d
        } else {
            let loc = location ?? Gherkin.Location(line: 0, column: 0)
            languageError = Gherkin.ParseError("Language not supported: \(name)", line: loc.line, column: loc.column)
        }
    }

    func setTokenMatched(
        _ token: inout Token,
        type: TokenType,
        text: String? = nil,
        keyword: String? = nil,
        keywordType: String? = nil,
        indent: Int? = nil,
        items: [(column: Int, text: String)] = []
    ) {
        token.matchedType = type
        token.matchedText = text.map { String($0.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n"))) }
        token.matchedKeyword = keyword
        token.matchedKeywordType = keywordType
        let resolvedIndent: Int
        if let i = indent {
            resolvedIndent = i
        } else if let line = token.line {
            resolvedIndent = line.indent
        } else {
            resolvedIndent = 0
        }
        token.matchedIndent = resolvedIndent
        token.matchedItems = items
        token.location = Gherkin.Location(line: token.location.line, column: resolvedIndent + 1)
        token.matchedGherkinDialect = dialectName
    }

    // MARK: Match methods

    @discardableResult
    func matchEOF(_ token: inout Token) -> Bool {
        guard token.isEOF else { return false }
        setTokenMatched(&token, type: .eof)
        return true
    }

    @discardableResult
    func matchEmpty(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        guard line.isEmpty else { return false }
        setTokenMatched(&token, type: .empty, indent: 0)
        return true
    }

    @discardableResult
    func matchComment(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        guard line.startsWith("#") else { return false }
        let text = line.lineText
        setTokenMatched(&token, type: .comment, text: text, indent: 0)
        return true
    }

    @discardableResult
    func matchTagLine(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        guard line.startsWith("@") else { return false }

        // Strip inline comment (whitespace + #)
        var stripped = line.trimmedLineText
        let ns = stripped as NSString
        let full = NSRange(location: 0, length: ns.length)
        if let m = TokenMatcher.commentDelimiterPattern.firstMatch(in: stripped, range: full),
           let r = Range(m.range, in: stripped) {
            stripped = String(stripped[stripped.startIndex..<r.lowerBound])
        }

        // Parse tags by splitting on "@"
        var tags: [(column: Int, text: String)] = []
        var column = line.indent + 1
        let parts = stripped.split(separator: "@", omittingEmptySubsequences: false)

        for (i, part) in parts.enumerated() {
            if i == 0 {
                // Text before the first @; always empty since line starts with @.
                // Do not advance column here.
                continue
            }
            // Mirror Go: TrimRight whitespace, then check for ANY internal whitespace.
            let tagText = String(part.reversed().drop(while: { $0.isWhitespace }).reversed())
            if tagText.isEmpty { column += part.count + 1; continue }
            if tagText.contains(where: { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "\r" || $0 == "\u{000C}" }) {
                tagError = Gherkin.ParseError("A tag may not contain whitespace",
                    line: token.location.line, column: column)
                break
            }
            tags.append((column: column, text: "@" + tagText))
            column += 1 + part.count
        }

        setTokenMatched(&token, type: .tagLine, items: tags)
        return true
    }

    private func matchTitleLine(_ token: inout Token, type: TokenType, keywords: [String]) -> Bool {
        guard let line = token.line else { return false }
        for kw in keywords {
            if line.startsWithTitleKeyword(kw) {
                let text = line.getRestTrimmed(kw.count + 1)
                setTokenMatched(&token, type: type, text: text, keyword: kw)
                return true
            }
        }
        return false
    }

    @discardableResult
    func matchFeatureLine(_ token: inout Token) -> Bool {
        matchTitleLine(&token, type: .featureLine, keywords: dialect.featureKeywords)
    }

    @discardableResult
    func matchRuleLine(_ token: inout Token) -> Bool {
        matchTitleLine(&token, type: .ruleLine, keywords: dialect.ruleKeywords)
    }

    @discardableResult
    func matchBackgroundLine(_ token: inout Token) -> Bool {
        matchTitleLine(&token, type: .backgroundLine, keywords: dialect.backgroundKeywords)
    }

    @discardableResult
    func matchScenarioLine(_ token: inout Token) -> Bool {
        matchTitleLine(&token, type: .scenarioLine, keywords: dialect.scenarioKeywords)
            || matchTitleLine(&token, type: .scenarioLine, keywords: dialect.scenarioOutlineKeywords)
    }

    @discardableResult
    func matchExamplesLine(_ token: inout Token) -> Bool {
        matchTitleLine(&token, type: .examplesLine, keywords: dialect.examplesKeywords)
    }

    @discardableResult
    func matchStepLine(_ token: inout Token) -> Bool {
        guard let line = token.line else { return false }
        for kw in dialect.sortedStepKeywords {
            if line.startsWith(kw) {
                let text = line.getRestTrimmed(kw.count)
                let types = dialect.keywordTypes[kw] ?? []
                let kwType = types.count == 1 ? types[0] : "Unknown"
                setTokenMatched(&token, type: .stepLine, text: text, keyword: kw, keywordType: kwType)
                return true
            }
        }
        return false
    }

    @discardableResult
    func matchDocStringSeparator(_ token: inout Token) -> Bool {
        guard let line = token.line else { return false }
        if let active = activeDocStringSeparator {
            // Closing separator
            if line.startsWith(active) {
                let contentType = _defaultDocStringContentType()
                setTokenMatched(&token, type: .docStringSeparator,
                    text: contentType, keyword: active)
                activeDocStringSeparator = nil
                indentToRemove = 0
                return true
            }
            return false
        }
        // Opening separator
        let separators = [#"""""#, "```"]
        for sep in separators {
            if line.startsWith(sep) {
                let mediaType = line.getRestTrimmed(sep.count)
                activeDocStringSeparator = sep
                indentToRemove = line.indent
                setTokenMatched(&token, type: .docStringSeparator,
                    text: mediaType, keyword: sep)
                return true
            }
        }
        return false
    }

    @discardableResult
    func matchTableRow(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        guard line.startsWith("|") else { return false }
        let cells = line.tableCells
        setTokenMatched(&token, type: .tableRow, items: cells)
        return true
    }

    @discardableResult
    func matchLanguage(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        let nsLine = line.trimmedLineText as NSString
        let full = NSRange(location: 0, length: nsLine.length)
        guard let m = TokenMatcher.languagePattern.firstMatch(in: line.trimmedLineText, range: full) else {
            return false
        }
        let langRange = m.range(at: 1)
        let lang = nsLine.substring(with: langRange)
        setTokenMatched(&token, type: .language, text: lang)
        setDialect(lang, location: token.location)
        return true
    }

    @discardableResult
    func matchOther(_ token: inout Token) -> Bool {
        guard let line = token.line else { return false }
        var text = line.lineText
        let spaces = text.prefix(while: { $0 == " " || $0 == "\t" }).count
        if spaces > indentToRemove {
            text = String(text.dropFirst(indentToRemove))
        } else {
            text = line.trimmedLineText
        }
        setTokenMatched(&token, type: .other,
            text: unescapeDocString(text), indent: 0)
        return true
    }

    private func unescapeDocString(_ text: String) -> String {
        if activeDocStringSeparator == #"""""# {
            return text.replacingOccurrences(of: #"\"\"\""#, with: #"""""#)
        }
        if activeDocStringSeparator == "```" {
            return text.replacingOccurrences(of: "\\`\\`\\`", with: "```")
        }
        return text
    }

    func _defaultDocStringContentType() -> String? { nil }
}

// MARK: - Markdown Token Matcher

/// Matches tokens for Gherkin-in-Markdown (`.feature.md`) documents.
final class GherkinInMarkdownTokenMatcher: TokenMatcher {
    private var matchedFeatureLine = false

    private static let bulletPattern = try! NSRegularExpression(
        pattern: #"^(\s*[*+\-]\s*)"#)
    private static let headerPattern = try! NSRegularExpression(
        pattern: #"^(#{1,6}\s)"#)
    private static let gfmSeparatorPattern = try! NSRegularExpression(
        pattern: #"^:?-+:?$"#)
    private static let tagPattern = try! NSRegularExpression(
        pattern: #"`(@[^`]+)`"#)
    private static let tableIndentPattern = try! NSRegularExpression(
        pattern: #"^\s{2,5}\|"#)

    override func reset() {
        super.reset()
        matchedFeatureLine = false
    }

    override func matchFeatureLine(_ token: inout Token) -> Bool {
        guard !matchedFeatureLine else { return false }
        // Try "# Feature: blah"
        if matchMarkdownTitleLine(&token, type: .featureLine,
            prefix: GherkinInMarkdownTokenMatcher.headerPattern,
            keywords: dialect.featureKeywords, suffix: ":") {
            matchedFeatureLine = true
            return true
        }
        // Fallback: any line is the "feature" in markdown
        guard let line = token.line else { return false }
        let lineText = line.getLineText()
        setTokenMatched(&token, type: .featureLine, text: lineText)
        matchedFeatureLine = true
        return true
    }

    override func matchRuleLine(_ token: inout Token) -> Bool {
        matchMarkdownTitleLine(&token, type: .ruleLine,
            prefix: GherkinInMarkdownTokenMatcher.headerPattern,
            keywords: dialect.ruleKeywords, suffix: ":")
    }

    override func matchScenarioLine(_ token: inout Token) -> Bool {
        matchMarkdownTitleLine(&token, type: .scenarioLine,
            prefix: GherkinInMarkdownTokenMatcher.headerPattern,
            keywords: dialect.scenarioKeywords, suffix: ":") ||
        matchMarkdownTitleLine(&token, type: .scenarioLine,
            prefix: GherkinInMarkdownTokenMatcher.headerPattern,
            keywords: dialect.scenarioOutlineKeywords, suffix: ":")
    }

    override func matchBackgroundLine(_ token: inout Token) -> Bool {
        matchMarkdownTitleLine(&token, type: .backgroundLine,
            prefix: GherkinInMarkdownTokenMatcher.headerPattern,
            keywords: dialect.backgroundKeywords, suffix: ":")
    }

    override func matchExamplesLine(_ token: inout Token) -> Bool {
        matchMarkdownTitleLine(&token, type: .examplesLine,
            prefix: GherkinInMarkdownTokenMatcher.headerPattern,
            keywords: dialect.examplesKeywords, suffix: ":")
    }

    override func matchStepLine(_ token: inout Token) -> Bool {
        matchMarkdownTitleLine(&token, type: .stepLine,
            prefix: GherkinInMarkdownTokenMatcher.bulletPattern,
            keywords: dialect.sortedStepKeywords, suffix: "")
    }

    override func matchTableRow(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        let text = line.getLineText(0)
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard GherkinInMarkdownTokenMatcher.tableIndentPattern.firstMatch(in: text, range: full) != nil else {
            return false
        }
        let cells = line.tableCells
        if isGFMTableSeparator(cells) { return false }
        setTokenMatched(&token, type: .tableRow, keyword: "|", items: cells)
        return true
    }

    private func isGFMTableSeparator(_ cells: [(column: Int, text: String)]) -> Bool {
        let ns = GherkinInMarkdownTokenMatcher.gfmSeparatorPattern
        return cells.contains { cell in
            let text = cell.text as NSString
            return ns.firstMatch(in: cell.text, range: NSRange(location: 0, length: text.length)) != nil
        }
    }

    override func matchComment(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        if line.startsWith("|") {
            let cells = line.tableCells
            if isGFMTableSeparator(cells) {
                setTokenMatched(&token, type: .empty, indent: 0)
                return true
            }
        }
        return false
    }

    override func matchEmpty(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        // In markdown, a line is "empty" if it matches none of the structured patterns
        var t = Token(line: line, location: token.location)
        t.matchedType = token.matchedType
        if !matchTagLine(&t) && !matchFeatureLine(&t) && !matchScenarioLine(&t) &&
            !matchBackgroundLine(&t) && !matchExamplesLine(&t) && !matchRuleLine(&t) &&
            !matchTableRow(&t) && !matchComment(&t) && !matchLanguage(&t) &&
            !matchDocStringSeparator(&t) && !matchEOF(&t) && !matchStepLine(&t) {
            setTokenMatched(&token, type: .empty, indent: 0)
            return true
        }
        if line.isEmpty {
            setTokenMatched(&token, type: .empty, indent: 0)
            return true
        }
        return false
    }

    override func matchTagLine(_ token: inout Token) -> Bool {
        guard let line = token.line, !token.isEOF else { return false }
        let text = line.getLineText()
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        let matches = GherkinInMarkdownTokenMatcher.tagPattern.matches(in: text, range: full)
        guard !matches.isEmpty else { return false }

        var tags: [(column: Int, text: String)] = []
        for m in matches {
            let range = m.range(at: 1)
            let tagName = ns.substring(with: range)
            // column is the position of "`" + 1 in original line
            let start = Range(m.range(at: 0), in: text)!
            let col = line.indent + text.distance(from: text.startIndex, to: start.lowerBound) + 2
            tags.append((column: col, text: tagName))
        }
        setTokenMatched(&token, type: .tagLine, items: tags)
        return true
    }

    override func matchLanguage(_ token: inout Token) -> Bool {
        // Language headers are not supported in Markdown Gherkin
        return false
    }

    override func matchDocStringSeparator(_ token: inout Token) -> Bool {
        guard let line = token.line else { return false }
        if activeDocStringSeparator == nil {
            // Try opening ``` or """"
            for sep in [#"""""#, "````", "```"] {
                if line.startsWith(sep) {
                    let mediaType = line.getRestTrimmed(sep.count)
                    activeDocStringSeparator = sep
                    indentToRemove = line.indent
                    setTokenMatched(&token, type: .docStringSeparator,
                        text: mediaType, keyword: sep)
                    return true
                }
            }
            return false
        } else {
            return super.matchDocStringSeparator(&token)
        }
    }

    override func _defaultDocStringContentType() -> String? { "" }

    private func matchMarkdownTitleLine(
        _ token: inout Token,
        type: TokenType,
        prefix: NSRegularExpression,
        keywords: [String],
        suffix: String
    ) -> Bool {
        guard let line = token.line else { return false }
        let text = line.getLineText()
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)

        for kw in keywords {
            let escaped = NSRegularExpression.escapedPattern(for: kw)
            let pattern = prefix.pattern + "(\(escaped))\(NSRegularExpression.escapedPattern(for: suffix))(.*)"
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            guard let m = regex.firstMatch(in: text, range: full) else { continue }

            let prefixStr = ns.substring(with: m.range(at: 1))
            let kwStr = ns.substring(with: m.range(at: 2))
            let textStr = ns.substring(with: m.range(at: 3)).trimmingCharacters(in: .whitespaces)
            let col = line.indent + prefixStr.count

            var kwType: String? = nil
            if type == .stepLine {
                let types = dialect.keywordTypes[kwStr] ?? []
                kwType = types.count == 1 ? types[0] : (types.isEmpty ? nil : "Unknown")
            }

            setTokenMatched(&token, type: type, text: textStr, keyword: kwStr,
                keywordType: kwType, indent: col)
            return true
        }
        return false
    }
}
