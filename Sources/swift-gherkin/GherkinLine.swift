import Foundation

/// Represents a single line of a Gherkin source document.
final class GherkinLine {
    let lineText: String
    let lineNumber: Int
    let trimmedLineText: String
    let indent: Int

    init(lineText: String, lineNumber: Int) {
        // Normalize Windows-style line endings: strip trailing \r if present.
        let normalized = lineText.hasSuffix("\r") ? String(lineText.dropLast()) : lineText
        self.lineText = normalized
        self.lineNumber = lineNumber
        let trimmed = normalized.hasPrefix(" ") || normalized.hasPrefix("\t")
            ? String(normalized.drop(while: { $0 == " " || $0 == "\t" }))
            : normalized
        self.trimmedLineText = trimmed
        self.indent = normalized.count - trimmed.count
    }

    var isEmpty: Bool { trimmedLineText.isEmpty }

    func startsWith(_ prefix: String) -> Bool {
        trimmedLineText.hasPrefix(prefix)
    }

    func startsWithTitleKeyword(_ keyword: String) -> Bool {
        trimmedLineText.hasPrefix(keyword + ":")
    }

    /// Returns the rest of the line after the given number of characters, trimmed.
    func getRestTrimmed(_ length: Int) -> String {
        guard length <= trimmedLineText.count else { return "" }
        let idx = trimmedLineText.index(trimmedLineText.startIndex, offsetBy: length)
        return String(trimmedLineText[idx...]).trimmingCharacters(in: .whitespaces)
    }

    /// Returns the line text starting from `indentToRemove` positions from the beginning.
    /// If `indentToRemove < 0` or `indentToRemove > indent`, returns trimmedLineText.
    func getLineText(_ indentToRemove: Int = -1) -> String {
        if indentToRemove < 0 || indentToRemove > indent {
            return trimmedLineText
        }
        let idx = lineText.index(lineText.startIndex, offsetBy: indentToRemove)
        return String(lineText[idx...])
    }

    /// Parses table cells from the trimmed line text.
    var tableCells: [(column: Int, text: String)] {
        var cells: [(column: Int, text: String)] = []
        let text = trimmedLineText
        guard text.hasPrefix("|") else { return cells }

        var cell: [Character] = []
        var startCol = indent + 2 // column of first char after opening |
        var col = indent + 2      // current column

        // Whitespace predicate matching Go's isSpaceAndNotNewLine (includes U+00A0)
        let isSpaceNotNewline: (Character) -> Bool = { ch in
            ch != "\n" && ch != "\r" && ch.isWhitespace
        }

        var idx = text.index(after: text.startIndex) // skip leading |

        while idx < text.endIndex {
            let ch = text[idx]
            if ch == "|" {
                let raw = String(cell)
                // Leading Unicode-aware trim
                let lstripped = String(raw.drop(while: isSpaceNotNewline))
                let cellIndent = raw.count - lstripped.count
                // Trailing Unicode-aware trim
                let finalStr = String(String(lstripped.reversed().drop(while: isSpaceNotNewline)).reversed())
                cells.append((column: startCol + cellIndent, text: finalStr))
                cell = []
                startCol = col + 1
            } else if ch == "\\" {
                // escape
                let nextIdx = text.index(after: idx)
                if nextIdx < text.endIndex {
                    let next = text[nextIdx]
                    if next == "n" {
                        cell.append("\n")
                    } else if next == "|" || next == "\\" {
                        cell.append(next)
                    } else {
                        cell.append("\\")
                        cell.append(next)
                    }
                    idx = text.index(after: nextIdx)
                    col += 2
                    continue
                } else {
                    cell.append(ch)
                }
            } else {
                cell.append(ch)
            }
            idx = text.index(after: idx)
            col += 1
        }

        return cells
    }

    /// Parses @tags from the trimmed line text.
    var tags: [(column: Int, text: String)] {
        var result: [(column: Int, text: String)] = []
        let text = trimmedLineText
        // Strip inline comment: anything after whitespace + "#"
        let stripped: String
        if let range = text.range(of: "\\s+#", options: .regularExpression) {
            stripped = String(text[text.startIndex..<range.lowerBound])
        } else {
            stripped = text
        }

        let parts = stripped.split(separator: "@", omittingEmptySubsequences: false)
        var column = indent + 1

        for (i, part) in parts.enumerated() {
            if i == 0 { column += part.count + 1; continue }
            // part is the content after "@"
            let tagText = String(part).trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            if !tagText.isEmpty {
                result.append((column: column, text: "@" + tagText))
                column += 1 + part.count
            }
        }

        return result
    }
}
