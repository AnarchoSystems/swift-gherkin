import Foundation
import Testing
@testable import Gherkin

fileprivate func repoRoot() -> URL {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<3 { url.deleteLastPathComponent() }
    return url
}

fileprivate func testDataRoot() -> URL {
    repoRoot().appendingPathComponent("testdata")
}

fileprivate func relativeFixtureURI(for featureURL: URL) -> String {
    let prefix = repoRoot().appendingPathComponent("testdata").path + "/"
    let suffix = String(featureURL.path.dropFirst(prefix.count))
    return "../testdata/" + suffix
}

fileprivate func normalize(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
}

fileprivate func readString(at url: URL) throws -> String {
    try String(contentsOf: url, encoding: .utf8)
}

fileprivate func encode(_ envelopes: [Gherkin.Envelope]) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try envelopes
        .map { try String(decoding: encoder.encode($0), as: UTF8.self) }
        .joined(separator: "\n") + "\n"
}

fileprivate func canonicalizeNDJSON(_ text: String) throws -> String {
    let lines = text.split(whereSeparator: \ .isNewline)
    let canonicalLines = try lines.filter { !$0.isEmpty }.map { rawLine in
        let data = Data(rawLine.utf8)
        let json = try JSONSerialization.jsonObject(with: data, options: [])
        let canonical = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        return String(decoding: canonical, as: UTF8.self)
    }
    return canonicalLines.joined(separator: "\n") + "\n"
}

struct GoodExample: Sendable, CustomStringConvertible {
    let featureURL: URL
    let uri: String
    let tokensURL: URL
    let astURL: URL
    let picklesURL: URL
    let sourceURL: URL

    var description: String { featureURL.lastPathComponent }
}

struct BadExample: Sendable, CustomStringConvertible {
    let featureURL: URL
    let uri: String
    let errorsURL: URL

    var description: String { featureURL.lastPathComponent }
}

fileprivate func discoverGoodExamples() throws -> [GoodExample] {
    let root = testDataRoot().appendingPathComponent("good")
    let urls = try FileManager.default.contentsOfDirectory(
        at: root,
        includingPropertiesForKeys: nil,
        options: [.skipsHiddenFiles])
    return urls
        .filter { $0.pathExtension == "feature" || $0.pathExtension == "md" }
        .sorted { $0.path < $1.path }
        .map { featureURL in
            GoodExample(
                featureURL: featureURL,
                uri: relativeFixtureURI(for: featureURL),
                tokensURL: URL(fileURLWithPath: featureURL.path + ".tokens"),
                astURL: URL(fileURLWithPath: featureURL.path + ".ast.ndjson"),
                picklesURL: URL(fileURLWithPath: featureURL.path + ".pickles.ndjson"),
                sourceURL: URL(fileURLWithPath: featureURL.path + ".source.ndjson"))
        }
}

fileprivate func discoverBadExamples() throws -> [BadExample] {
    let root = testDataRoot().appendingPathComponent("bad")
    let urls = try FileManager.default.contentsOfDirectory(
        at: root,
        includingPropertiesForKeys: nil,
        options: [.skipsHiddenFiles])
    return urls
        .filter { $0.pathExtension == "feature" }
        .sorted { $0.path < $1.path }
        .map { featureURL in
            BadExample(
                featureURL: featureURL,
                uri: relativeFixtureURI(for: featureURL),
                errorsURL: URL(fileURLWithPath: featureURL.path + ".errors.ndjson"))
        }
}

fileprivate let goodExamples: [GoodExample] = (try? discoverGoodExamples()) ?? []
fileprivate let badExamples: [BadExample] = (try? discoverBadExamples()) ?? []

struct GherkinTests {
    @Test
    func parsesMinimalFeature() throws {
        let doc = try Parser().parse(source: "Feature: Minimal\n\n  Scenario: minimalistic\n    Given the minimalism\n")
        let feature = try #require(doc.feature)
        #expect(feature.name == "Minimal")
        #expect(feature.language == "en")
        #expect(feature.keyword == "Feature")
        #expect(feature.children.count == 1)
    }

    @Test
    func parsesMultipleScenarios() throws {
        let source = "Feature: Multi\n  Scenario: first\n    Given a\n  Scenario: second\n    When b\n"
        let doc = try Parser().parse(source: source)
        let feature = try #require(doc.feature)
        #expect(feature.children.count == 2)
    }

    @Test
    func emitsSourceEnvelope() throws {
        let src = "Feature: Hello\n"
        let envelopes = try Gherkin.generateMessages(
            source: src, uri: "hello.feature",
            options: .init(includeSource: true, includeGherkinDocument: false, includePickles: false))
        #expect(envelopes.count == 1)
        #expect(envelopes[0].source?.data == src)
        #expect(envelopes[0].source?.uri == "hello.feature")
    }

    @Test
    func emitsGherkinDocumentEnvelope() throws {
        let envelopes = try Gherkin.generateMessages(
            source: "Feature: X\n  Scenario: y\n    Given z\n",
            uri: "x.feature",
            options: .init(includeSource: false, includeGherkinDocument: true, includePickles: false))
        #expect(envelopes.count == 1)
        #expect(envelopes[0].gherkinDocument?.feature?.name == "X")
    }

    @Test
    func emitsPickleEnvelope() throws {
        let envelopes = try Gherkin.generateMessages(
            source: "Feature: P\n  Scenario: q\n    Given r\n",
            uri: "p.feature",
            options: .init(includeSource: false, includeGherkinDocument: false, includePickles: true))
        #expect(envelopes.count == 1)
        #expect(envelopes[0].pickle?.name == "q")
    }

    @Test(arguments: goodExamples)
    func goodExamplesMatchFixtures(_ example: GoodExample) throws {
        let source = try readString(at: example.featureURL)
        let expectedTokens = try readString(at: example.tokensURL)
        let expectedAst = try readString(at: example.astURL)
        let expectedPickles = try readString(at: example.picklesURL)
        let expectedSource = try readString(at: example.sourceURL)

        let tokens = try Gherkin.tokenize(fileAtPath: example.featureURL.path)
        #expect(normalize(tokens) == normalize(expectedTokens))

        let sourceEnvelopes = try Gherkin.generateMessages(source: source, uri: example.uri,
            options: .init(includeSource: true, includeGherkinDocument: false, includePickles: false))
        let astEnvelopes = try Gherkin.generateMessages(source: source, uri: example.uri,
            options: .init(includeSource: false, includeGherkinDocument: true, includePickles: false))
        let pickleEnvelopes = try Gherkin.generateMessages(source: source, uri: example.uri,
            options: .init(includeSource: false, includeGherkinDocument: false, includePickles: true))

        #expect(try canonicalizeNDJSON(try encode(sourceEnvelopes)) == canonicalizeNDJSON(expectedSource))
        #expect(try canonicalizeNDJSON(try encode(astEnvelopes)) == canonicalizeNDJSON(expectedAst))
        #expect(try canonicalizeNDJSON(try encode(pickleEnvelopes)) == canonicalizeNDJSON(expectedPickles))
    }

    @Test(arguments: badExamples)
    func badExamplesMatchFixtures(_ example: BadExample) throws {
        let source = try readString(at: example.featureURL)
        let expectedErrors = try readString(at: example.errorsURL)

        let envelopes = try Gherkin.generateMessages(source: source, uri: example.uri,
            options: .init(includeSource: false, includeGherkinDocument: true, includePickles: false))

        #expect(try canonicalizeNDJSON(try encode(envelopes)) == canonicalizeNDJSON(expectedErrors))
    }

    @Test(arguments: goodExamples)
    func goodExamplesLoadFromDisk(_ example: GoodExample) throws {
        let loaded = try Gherkin.generateMessages(fileAtPath: example.featureURL.path,
            options: .init(includeSource: false, includeGherkinDocument: true, includePickles: false))
        #expect(!loaded.isEmpty)
    }

    @Test
    func incrementingIdsAreStable() throws {
        let opts = Gherkin.GenerateMessagesOptions(
            includeSource: false,
            includeGherkinDocument: true,
            includePickles: true,
            idGenerator: Gherkin.IncrementingIdGenerator())
        let envelopes = try Gherkin.generateMessages(
            source: "Feature: Ids\n  Scenario: s\n    Given g\n",
            uri: "ids.feature",
            options: opts)
        // Step endRule fires before scenario, so step gets id "0", scenario gets "1"
        let scenario = envelopes.first(where: { $0.gherkinDocument != nil })?.gherkinDocument?.feature?.children.first?.scenario
        #expect(scenario?.id == "1")
        #expect(scenario?.steps.first?.id == "0")
    }

    @Test
    func i18nDialectParsed() throws {
        let doc = try Parser().parse(
            source: "# language: fr\nFonctionnalit\u{00E9}: test\n  Sc\u{00E9}nario: s1\n    \u{00C9}tant donn\u{00E9} x\n")
        #expect(doc.feature?.language == "fr")
    }
}
