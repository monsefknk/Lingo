import Foundation

public struct Finding: Equatable, Sendable {
    public enum Severity: String, Sendable, Comparable {
        case warning, error
        public static func < (a: Severity, b: Severity) -> Bool { a == .warning && b == .error }
    }

    public enum Rule: String, Sendable, CaseIterable {
        case missing, untranslated, needsReview = "needs-review", placeholders, stale
    }

    public var severity: Severity
    public var rule: Rule
    public var key: String
    public var language: String?
    public var message: String
}

public struct Coverage: Equatable, Sendable {
    public var language: String
    public var translated: Int
    public var total: Int
    public var percent: Double { total == 0 ? 100 : Double(translated) * 100 / Double(total) }
}

public struct Linter: Sendable {
    public var languages: [String]?
    /// Rules to skip entirely.
    public var disabled: Set<Finding.Rule>

    public init(languages: [String]? = nil, disabled: Set<Finding.Rule> = []) {
        self.languages = languages
        self.disabled = disabled
    }

    public func lint(_ catalog: Catalog) -> [Finding] {
        let targets = languages ?? catalog.targetLanguages
        var issues: [Finding] = []

        for (key, entry) in catalog.strings.sorted(by: { $0.key < $1.key }) {
            if entry.extractionState == "stale" {
                issues.append(Finding(severity: .warning, rule: .stale, key: key, language: nil,
                                    message: "no longer used in code; remove it from the catalog"))
                continue
            }
            if entry.shouldTranslate == false { continue }
            let source = sourceVariants(key: key, entry: entry, catalog: catalog)

            for language in targets {
                guard let loc = entry.localizations?[language] else {
                    issues.append(Finding(severity: .error, rule: .missing, key: key, language: language,
                                        message: "has no \(language) translation"))
                    continue
                }
                for variant in loc.variants {
                    let label = variant.path.isEmpty ? "" : " (\(variant.path))"
                    if variant.state == "new" || variant.value.trimmingCharacters(in: .whitespaces).isEmpty {
                        issues.append(Finding(severity: .error, rule: .untranslated, key: key, language: language,
                                            message: "\(language) translation\(label) is empty or not started"))
                        continue
                    }
                    if variant.state == "needs_review" {
                        issues.append(Finding(severity: .warning, rule: .needsReview, key: key, language: language,
                                            message: "\(language) translation\(label) is marked as needing review"))
                    }
                    if let problem = placeholderProblem(variant, source: source) {
                        issues.append(Finding(severity: .error, rule: .placeholders, key: key, language: language,
                                            message: "\(language)\(label): \(problem)"))
                    }
                }
            }
        }
        return issues.filter { !disabled.contains($0.rule) }
    }

    public func coverage(_ catalog: Catalog) -> [Coverage] {
        let targets = languages ?? catalog.targetLanguages
        let keys = catalog.strings.filter { $0.value.extractionState != "stale" && $0.value.shouldTranslate != false }
        return targets.map { language in
            let done = keys.values.filter { entry in
                guard let variants = entry.localizations?[language]?.variants, !variants.isEmpty else { return false }
                return variants.allSatisfy { $0.state != "new" && !$0.value.isEmpty }
            }.count
            return Coverage(language: language, translated: done, total: keys.count)
        }
    }

    // MARK: Placeholders

    /// The source-language variants to compare against. Without an explicit source value, the key is the source text.
    private func sourceVariants(key: String, entry: Catalog.Entry, catalog: Catalog) -> [Variant] {
        let explicit = entry.localizations?[catalog.sourceLanguage]?.variants ?? []
        return explicit.isEmpty ? [Variant(path: "", state: nil, value: key)] : explicit
    }

    private func placeholderProblem(_ variant: Variant, source: [Variant]) -> String? {
        // Compare with the matching source variant if there is one, else with the richest source string
        // (the "other" plural form usually carries every argument).
        let reference = source.first { $0.path == variant.path }
            ?? source.max { Placeholders.parse($0.value).count < Placeholders.parse($1.value).count }
        guard let reference else { return nil }
        let want = Placeholders.parse(reference.value)
        let got = Placeholders.parse(variant.value)

        if variant.isPlural {
            // Plural forms may drop the count ("One item" for "%lld items"), but may not add or change arguments.
            var pool = want.map(\.kind)
            for p in got {
                guard let i = pool.firstIndex(of: p.kind) else {
                    return "uses \(p.spec), which the source \"\(reference.value)\" doesn't have"
                }
                pool.remove(at: i)
            }
            return nil
        }

        let w = Placeholders.byPosition(want), g = Placeholders.byPosition(got)
        for position in Set(w.keys).union(g.keys).sorted() {
            switch (w[position], g[position]) {
            case let (a?, b?) where !a.isCompatible(with: b):
                return "argument \(position) is \(b.spec) but the source uses \(a.spec)"
            case let (a?, nil):
                return "is missing \(a.spec) (argument \(position))"
            case let (nil, b?):
                return "has an extra \(b.spec) (argument \(position))"
            default:
                continue
            }
        }
        return nil
    }
}
