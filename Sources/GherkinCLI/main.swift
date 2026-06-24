import Foundation
import Gherkin

struct CLIOptions {
    var includeSource = true
    var includeAST = true
    var includePickles = true
    var paths: [String] = []
}

func parseOptions() -> CLIOptions {
    var options = CLIOptions()
    for argument in CommandLine.arguments.dropFirst() {
        switch argument {
        case "--no-source":       options.includeSource = false
        case "--no-ast":          options.includeAST = false
        case "--no-pickles":      options.includePickles = false
        case "--predictable-ids": break  // always incrementing in this implementation
        default:                  options.paths.append(argument)
        }
    }
    return options
}

let opts = parseOptions()

if opts.paths.isEmpty {
    fputs("usage: gherkin [--no-source] [--no-ast] [--no-pickles] [--predictable-ids] <file>...\n", stderr)
    exit(1)
}

let encoder = JSONEncoder()
encoder.outputFormatting = .sortedKeys

let genOpts = Gherkin.GenerateMessagesOptions(
    includeSource: opts.includeSource,
    includeGherkinDocument: opts.includeAST,
    includePickles: opts.includePickles,
    idGenerator: Gherkin.IncrementingIdGenerator())

for path in opts.paths {
    do {
        let envelopes = try Gherkin.generateMessages(fileAtPath: path, options: genOpts)
        for envelope in envelopes {
            let data = try encoder.encode(envelope)
            if let line = String(data: data, encoding: .utf8) {
                print(line)
            }
        }
    } catch {
        fputs("\(error)\n", stderr)
        exit(1)
    }
}
