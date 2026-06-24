import Foundation
import Gherkin

let paths = Array(CommandLine.arguments.dropFirst())
if paths.isEmpty {
    fputs("usage: gherkin-generate-tokens <file>...\n", stderr)
    exit(1)
}

for path in paths {
    do {
        let output = try Gherkin.tokenize(fileAtPath: path)
        print(output, terminator: "")
    } catch {
        fputs("\(error)\n", stderr)
        exit(1)
    }
}
