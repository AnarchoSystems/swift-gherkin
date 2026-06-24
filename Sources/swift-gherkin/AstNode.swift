import Foundation

/// Stores sub-nodes assembled during a parser rule, keyed by TokenType or RuleType.
final class AstNode {
    let ruleType: RuleType
    var subNodes: [Int: [Any]] = [:]  // keyed by raw Int of TokenType or RuleType

    init(ruleType: RuleType) {
        self.ruleType = ruleType
    }

    func add(key: Int, value: Any) {
        subNodes[key, default: []].append(value)
    }

    func getSingle<T>(key: Int) -> T? {
        subNodes[key]?.first as? T
    }

    func getItems<T>(key: Int) -> [T] {
        (subNodes[key] ?? []).compactMap { $0 as? T }
    }

    func getToken(tokenType: TokenType) -> Token? {
        getSingle(key: tokenType.rawValue)
    }

    func getTokens(tokenType: TokenType) -> [Token] {
        getItems(key: tokenType.rawValue)
    }

    func getRuleNode(ruleType: RuleType) -> AstNode? {
        getSingle(key: ruleType.rawValue)
    }

    func getRuleNodes(ruleType: RuleType) -> [AstNode] {
        getItems(key: ruleType.rawValue)
    }
}
