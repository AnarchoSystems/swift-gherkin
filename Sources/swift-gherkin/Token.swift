import Foundation

// MARK: - Token types (mirrors the 15 terminal symbols in the Gherkin grammar)

enum TokenType: Int, CaseIterable, CustomStringConvertible {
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

    var description: String {
        switch self {
        case .none: return "None"
        case .eof: return "EOF"
        case .empty: return "Empty"
        case .comment: return "Comment"
        case .tagLine: return "TagLine"
        case .featureLine: return "FeatureLine"
        case .ruleLine: return "RuleLine"
        case .backgroundLine: return "BackgroundLine"
        case .scenarioLine: return "ScenarioLine"
        case .examplesLine: return "ExamplesLine"
        case .stepLine: return "StepLine"
        case .docStringSeparator: return "DocStringSeparator"
        case .tableRow: return "TableRow"
        case .language: return "Language"
        case .other: return "Other"
        }
    }
}

// MARK: - Token

struct Token {
    /// The underlying source line (nil for EOF).
    let line: GherkinLine?
    var location: Gherkin.Location

    var matchedType: TokenType = .none
    var matchedKeyword: String? = nil
    var matchedKeywordType: String? = nil
    var matchedText: String? = nil
    var matchedIndent: Int = 0
    var matchedItems: [(column: Int, text: String)] = []
    var matchedGherkinDialect: String = ""

    var isEOF: Bool { line == nil }

    init(line: GherkinLine?, location: Gherkin.Location) {
        self.line = line
        self.location = location
    }

    var tokenValue: String {
        isEOF ? "EOF" : (line?.getLineText(-1) ?? "")
    }
}

// MARK: - Token scanner

/// Splits a Gherkin source string into a sequence of line tokens.
final class TokenScanner {
    private let lines: [String]
    private var index: Int = 0

    init(source: String) {
        var ls = source.components(separatedBy: "\n")
        // Strip trailing blank line that results from a trailing newline.
        if ls.last?.trimmingCharacters(in: .whitespaces).isEmpty == true {
            ls.removeLast()
        }
        self.lines = ls
    }

    /// Read the next token. Returns an EOF token when exhausted.
    func read() -> Token {
        let lineNumber = index + 1
        if index >= lines.count {
            return Token(line: nil, location: Gherkin.Location(line: lineNumber, column: 0))
        }
        let lineText = lines[index]
        index += 1
        let gline = GherkinLine(lineText: lineText, lineNumber: lineNumber)
        return Token(line: gline, location: Gherkin.Location(line: lineNumber, column: 0))
    }
}
