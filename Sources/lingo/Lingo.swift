import ArgumentParser
import Foundation
import LingoCore

@main
struct Lingo: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Lint Xcode String Catalogs (.xcstrings) for missing translations and broken placeholders.",
        subcommands: [Check.self, Stats.self],
        defaultSubcommand: Check.self)
}

struct Options: ParsableArguments {
    @Argument(help: "One or more .xcstrings files.") var files: [String]
    @Option(help: "Comma-separated languages to require (default: every language in the catalog).")
    var languages: String?

    var languageList: [String]? { languages?.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) } }

    func load(_ path: String) throws -> Catalog {
        do { return try Catalog.load(Data(contentsOf: URL(fileURLWithPath: path))) }
        catch { throw ValidationError("Could not read \(path): \(error.localizedDescription)") }
    }
}

enum Format: String, ExpressibleByArgument, CaseIterable { case text, github, json }

struct Check: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Report problems; exits with 1 when there are errors.")

    @OptionGroup var options: Options
    @Option(help: "Output format: text, github or json.") var format = Format.text
    @Option(name: .customLong("disable"), help: "Rule to skip (repeatable): \(Finding.Rule.allCases.map(\.rawValue).joined(separator: ", ")).")
    var disabled: [String] = []
    @Flag(help: "Treat warnings as errors.") var strict = false

    func run() throws {
        let rules = Set(try disabled.map { name in
            guard let rule = Finding.Rule(rawValue: name) else { throw ValidationError("Unknown rule '\(name)'") }
            return rule
        })
        let linter = Linter(languages: options.languageList, disabled: rules)
        var failed = false
        for file in options.files {
            let issues = linter.lint(try options.load(file))
            switch format {
            case .text: print(Report.text(issues, file: file))
            case .github: if !issues.isEmpty { print(Report.github(issues, file: file)) }
            case .json: print(Report.json(issues))
            }
            failed = failed || issues.contains { $0.severity == .error || strict }
        }
        if failed { throw ExitCode(1) }
    }
}

struct Stats: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show translation coverage per language.")
    @OptionGroup var options: Options

    func run() throws {
        for file in options.files {
            let catalog = try options.load(file)
            print("\(file)  (source: \(catalog.sourceLanguage), \(catalog.strings.count) keys)")
            print(Report.coverage(Linter(languages: options.languageList).coverage(catalog)))
        }
    }
}
