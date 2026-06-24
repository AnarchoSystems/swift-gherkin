import Foundation

/// Compiles a `GherkinDocument` into a list of `Pickle` objects.
public final class PickleCompiler {
    private var newId: any Gherkin.IdGenerator

    public init(idGenerator: any Gherkin.IdGenerator = Gherkin.IncrementingIdGenerator()) {
        self.newId = idGenerator
    }

    public func compile(document: Gherkin.GherkinDocument, uri: String) -> [Gherkin.Pickle] {
        var pickles: [Gherkin.Pickle] = []
        guard let feature = document.feature else { return pickles }
        let language = feature.language
        compileFeature(
            feature: feature,
            featureTags: feature.tags,
            featureBackgroundSteps: [],
            uri: uri,
            language: language,
            into: &pickles)
        return pickles
    }

    private func compileFeature(
        feature: Gherkin.Feature,
        featureTags: [Gherkin.Tag],
        featureBackgroundSteps: [Gherkin.Step],
        uri: String,
        language: String,
        into pickles: inout [Gherkin.Pickle]
    ) {
        var bgSteps: [Gherkin.Step] = []

        for child in feature.children {
            if let background = child.background {
                bgSteps.append(contentsOf: background.steps)
            } else if let rule = child.rule {
                compileRule(
                    rule: rule,
                    featureTags: featureTags,
                    featureBackgroundSteps: bgSteps,
                    uri: uri,
                    language: language,
                    into: &pickles)
            } else if let scenario = child.scenario {
                if scenario.examples.isEmpty {
                    compileScenario(
                        scenario: scenario,
                        inheritedTags: featureTags,
                        backgroundSteps: bgSteps,
                        uri: uri,
                        language: language,
                        into: &pickles)
                } else {
                    compileScenarioOutline(
                        scenario: scenario,
                        inheritedTags: featureTags,
                        backgroundSteps: bgSteps,
                        uri: uri,
                        language: language,
                        into: &pickles)
                }
            }
        }
    }

    private func compileRule(
        rule: Gherkin.Rule,
        featureTags: [Gherkin.Tag],
        featureBackgroundSteps: [Gherkin.Step],
        uri: String,
        language: String,
        into pickles: inout [Gherkin.Pickle]
    ) {
        var bgSteps = featureBackgroundSteps
        let tags = featureTags + rule.tags

        for child in rule.children {
            if let background = child.background {
                bgSteps.append(contentsOf: background.steps)
            } else if let scenario = child.scenario {
                if scenario.examples.isEmpty {
                    compileScenario(
                        scenario: scenario,
                        inheritedTags: tags,
                        backgroundSteps: bgSteps,
                        uri: uri,
                        language: language,
                        into: &pickles)
                } else {
                    compileScenarioOutline(
                        scenario: scenario,
                        inheritedTags: tags,
                        backgroundSteps: bgSteps,
                        uri: uri,
                        language: language,
                        into: &pickles)
                }
            }
        }
    }

    private func compileScenario(
        scenario: Gherkin.Scenario,
        inheritedTags: [Gherkin.Tag],
        backgroundSteps: [Gherkin.Step],
        uri: String,
        language: String,
        into pickles: inout [Gherkin.Pickle]
    ) {
        var steps: [Gherkin.PickleStep] = []
        if !scenario.steps.isEmpty {
            steps = pickleSteps(backgroundSteps) + pickleSteps(scenario.steps)
        }
        let pickle = Gherkin.Pickle(
            astNodeIds: [scenario.id],
            id: newId.next(),
            language: language,
            location: scenario.location,
            name: scenario.name,
            steps: steps,
            tags: pickleTags(inheritedTags + scenario.tags),
            uri: uri)
        pickles.append(pickle)
    }

    private func compileScenarioOutline(
        scenario: Gherkin.Scenario,
        inheritedTags: [Gherkin.Tag],
        backgroundSteps: [Gherkin.Step],
        uri: String,
        language: String,
        into pickles: inout [Gherkin.Pickle]
    ) {
        for examples in scenario.examples {
            guard let tableHeader = examples.tableHeader else { continue }
            let variableCells = tableHeader.cells
            for valuesRow in examples.tableBody {
                let valueCells = valuesRow.cells
                var steps: [Gherkin.PickleStep] = []
                if !scenario.steps.isEmpty {
                    let bgPickleSteps = pickleSteps(backgroundSteps)
                    var previous = PickleStepKind.unknown
                    let outlineSteps = scenario.steps.map { step -> Gherkin.PickleStep in
                        let ps = pickleStepForOutline(
                            step: step,
                            variableCells: variableCells,
                            valueCells: valueCells,
                            valuesRowId: valuesRow.id,
                            previous: previous)
                        previous = PickleStepKind(stepType: ps.type)
                        return ps
                    }
                    steps = bgPickleSteps + outlineSteps
                }
                let name = interpolate(scenario.name, variables: variableCells, values: valueCells)
                let pickle = Gherkin.Pickle(
                    astNodeIds: [scenario.id, valuesRow.id],
                    id: newId.next(),
                    language: language,
                    location: valuesRow.location,
                    name: name,
                    steps: steps,
                    tags: pickleTags(inheritedTags + scenario.tags + examples.tags),
                    uri: uri)
                pickles.append(pickle)
            }
        }
    }

    private func pickleSteps(_ steps: [Gherkin.Step]) -> [Gherkin.PickleStep] {
        var previous = PickleStepKind.unknown
        return steps.map { step in
            let pickleStep = Gherkin.PickleStep(
                astNodeIds: [step.id],
                id: newId.next(),
                text: step.text,
                type: pickleStepType(stepKeywordType: step.keywordType, previous: previous).rawValue,
                argument: pickleArgument(step: step, variableCells: [], valueCells: []))
            previous = PickleStepKind(stepType: pickleStep.type)
            return pickleStep
        }
    }

    private func pickleStepForOutline(
        step: Gherkin.Step,
        variableCells: [Gherkin.TableCell],
        valueCells: [Gherkin.TableCell],
        valuesRowId: String,
        previous: PickleStepKind
    ) -> Gherkin.PickleStep {
        let text = interpolate(step.text, variables: variableCells, values: valueCells)
        let type = pickleStepType(stepKeywordType: step.keywordType, previous: previous)
        return Gherkin.PickleStep(
            astNodeIds: [step.id, valuesRowId],
            id: newId.next(),
            text: text,
            type: type.rawValue,
            argument: pickleArgument(step: step, variableCells: variableCells, valueCells: valueCells))
    }

    private func pickleArgument(
        step: Gherkin.Step,
        variableCells: [Gherkin.TableCell],
        valueCells: [Gherkin.TableCell]
    ) -> Gherkin.PickleStepArgument? {
        if let dt = step.dataTable {
            let rows = dt.rows.map { row in
                Gherkin.PickleTableRow(cells: row.cells.map { cell in
                    Gherkin.PickleTableCell(value: interpolate(cell.value, variables: variableCells, values: valueCells))
                })
            }
            return .dataTable(Gherkin.PickleTable(rows: rows))
        }
        if let ds = step.docString {
            let mediaType = ds.mediaType.map { interpolate($0, variables: variableCells, values: valueCells) }
            return .docString(Gherkin.PickleDocString(
                mediaType: mediaType,
                content: interpolate(ds.content, variables: variableCells, values: valueCells)))
        }
        return nil
    }

    private func pickleTags(_ tags: [Gherkin.Tag]) -> [Gherkin.PickleTag] {
        tags.map { Gherkin.PickleTag(astNodeId: $0.id, name: $0.name) }
    }

    private func interpolate(_ s: String, variables: [Gherkin.TableCell], values: [Gherkin.TableCell]) -> String {
        guard !variables.isEmpty else { return s }
        var result = s
        for (variable, value) in zip(variables, values) {
            result = result.replacingOccurrences(of: "<\(variable.value)>", with: value.value)
        }
        return result
    }

    private func pickleStepType(stepKeywordType: String, previous: PickleStepKind) -> PickleStepKind {
        switch stepKeywordType {
        case "Context":     return .context
        case "Action":      return .action
        case "Outcome":     return .outcome
        case "Conjunction": return previous == .unknown ? .unknown : previous
        default:            return .unknown
        }
    }
}

private enum PickleStepKind: String {
    case unknown = "Unknown"
    case context = "Context"
    case action = "Action"
    case outcome = "Outcome"

    init(stepType: String) {
        self = PickleStepKind(rawValue: stepType) ?? .unknown
    }
}
