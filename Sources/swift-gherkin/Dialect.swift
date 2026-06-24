/// A parsed Gherkin dialect with keyword lists for each grammar role.
struct Dialect: Sendable {
    let name: String
    let native: String
    let featureKeywords: [String]
    let ruleKeywords: [String]
    let scenarioKeywords: [String]
    let scenarioOutlineKeywords: [String]
    let backgroundKeywords: [String]
    let examplesKeywords: [String]
    let givenKeywords: [String]
    let whenKeywords: [String]
    let thenKeywords: [String]
    let andKeywords: [String]
    let butKeywords: [String]

    /// All step keywords sorted longest-first so matching is greedy.
    let sortedStepKeywords: [String]

    /// Maps a step keyword to its keyword type(s): "Context", "Action", "Outcome", "Conjunction".
    let keywordTypes: [String: [String]]

    private static let dialects: [String: Dialect] = _builtinDialects()

    init(name: String, native: String, spec: [String: [String]]) {
        self.name = name
        self.native = native
        featureKeywords = spec["feature"] ?? []
        ruleKeywords = spec["rule"] ?? []
        scenarioKeywords = spec["scenario"] ?? []
        scenarioOutlineKeywords = spec["scenarioOutline"] ?? []
        backgroundKeywords = spec["background"] ?? []
        examplesKeywords = spec["examples"] ?? []
        givenKeywords = spec["given"] ?? []
        whenKeywords = spec["when"] ?? []
        thenKeywords = spec["then"] ?? []
        andKeywords = spec["and"] ?? []
        butKeywords = spec["but"] ?? []

        let allStep = givenKeywords + whenKeywords + thenKeywords + andKeywords + butKeywords
        sortedStepKeywords = allStep.sorted { $0.count > $1.count }

        var kt: [String: [String]] = [:]
        func add(_ keywords: [String], type: String) {
            for kw in keywords { kt[kw, default: []].append(type) }
        }
        add(givenKeywords, type: "Context")
        add(whenKeywords, type: "Action")
        add(thenKeywords, type: "Outcome")
        add(andKeywords, type: "Conjunction")
        add(butKeywords, type: "Conjunction")
        keywordTypes = kt
    }

    static func dialect(forLanguage language: String) -> Dialect? {
        dialects[language]
    }

    static var defaultDialect: Dialect { dialects["en"]! }
}
