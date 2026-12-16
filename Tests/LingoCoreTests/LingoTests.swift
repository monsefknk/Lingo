import Foundation
import Testing
@testable import LingoCore

@Suite struct PlaceholderTests {
    @Test func parsesCommonSpecifiers() {
        let p = Placeholders.parse("Hi %@, %lld new, %.2f%% done, %5d")
        #expect(p.map(\.spec) == ["%@", "%lld", "%.2f", "%5d"])
        #expect(p.map(\.kind) == [.object, .integer, .double, .integer])
        #expect(p.map(\.position) == [1, 2, 3, 4])
    }

    @Test func positionalArguments() {
        let p = Placeholders.parse("%2$lld messages for %1$@")
        #expect(Placeholders.byPosition(p)[1]?.kind == .object)
        #expect(Placeholders.byPosition(p)[2]?.kind == .integer)
    }

    @Test func literalPercentAndTrailingPercent() {
        #expect(Placeholders.parse("100%% sure").isEmpty)
        #expect(Placeholders.parse("50%").isEmpty)
    }

    @Test func lengthModifiersShareAKind() {
        let a = Placeholders.parse("%d")[0], b = Placeholders.parse("%lld")[0]
        #expect(a.isCompatible(with: b))
        #expect(!a.isCompatible(with: Placeholders.parse("%u")[0]))
    }
}

@Suite struct LinterTests {
    private func catalog() throws -> Catalog {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Examples/Localizable.xcstrings")
        return try Catalog.load(Data(contentsOf: url))
    }

    private func issues(_ rule: Finding.Rule, _ language: String? = nil) throws -> [Finding] {
        try Linter().lint(catalog()).filter { $0.rule == rule && (language == nil || $0.language == language) }
    }

    @Test func findsTargetLanguages() throws {
        #expect(try catalog().targetLanguages == ["de", "fr"])
    }

    @Test func reorderedPositionalArgumentsAreFine() throws {
        #expect(try issues(.placeholders, "fr").isEmpty)
    }

    @Test func missingAndWrongPlaceholders() throws {
        let messages = try issues(.placeholders, "de").map(\.message).sorted()
        #expect(messages.count == 3)
        #expect(messages.contains { $0.contains("missing %lld") })
        #expect(messages.contains { $0.contains("plural.other") && $0.contains("%@") })
        #expect(messages.contains { $0.contains("%d") && $0.contains("%.1f") })
    }

    @Test func pluralOneMayDropTheCount() throws {
        #expect(try !issues(.placeholders, "fr").contains { $0.message.contains("plural.one") })
    }

    @Test func missingUntranslatedAndReview() throws {
        #expect(try issues(.missing).map { "\($0.key)|\($0.language!)" } == ["Delete|de"])
        #expect(try issues(.untranslated).map(\.key) == ["Delete"])
        #expect(try issues(.needsReview).map(\.key) == ["Settings"])
    }

    @Test func staleAndDoNotTranslate() throws {
        let all = try Linter().lint(catalog())
        #expect(all.filter { $0.rule == .stale }.map(\.key) == ["Old onboarding title"])
        #expect(!all.contains { $0.key == "GitHub" })
    }

    @Test func disabledRulesAndLanguageFilter() throws {
        let only = try Linter(languages: ["fr"], disabled: [.stale]).lint(catalog())
        #expect(only.allSatisfy { $0.language == "fr" })
        #expect(only.map(\.rule) == [.untranslated])
    }

    @Test func coverage() throws {
        let rows = try Linter().coverage(catalog())
        // 5 translatable keys: de translates 4 (Delete missing), fr 4 (Delete not started).
        #expect(rows == [Coverage(language: "de", translated: 4, total: 5), Coverage(language: "fr", translated: 4, total: 5)])
    }

    @Test func githubAnnotations() {
        let issue = Finding(severity: .error, rule: .missing, key: "Done", language: "fr", message: "has no fr translation")
        #expect(Report.github([issue], file: "A.xcstrings") == "::error file=A.xcstrings,title=missing::\"Done\" has no fr translation")
    }
}
