import Foundation

/// The parts of an Xcode String Catalog (`.xcstrings`) that matter for linting.
/// Unknown keys (substitutions, extraction metadata) are ignored, so newer catalogs still decode.
public struct Catalog: Decodable, Sendable {
    public var sourceLanguage: String
    public var strings: [String: Entry]

    public struct Entry: Decodable, Sendable {
        public var comment: String?
        public var extractionState: String?
        public var shouldTranslate: Bool?
        public var localizations: [String: Localization]?
    }

    public struct Localization: Decodable, Sendable {
        public var stringUnit: StringUnit?
        /// e.g. `["plural": ["one": …, "other": …]]` or `["device": ["iphone": …]]`.
        public var variations: [String: [String: Localization]]?
    }

    public struct StringUnit: Decodable, Sendable {
        public var state: String?
        public var value: String
    }

    public static func load(_ data: Data) throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: data)
    }

    /// Every language mentioned anywhere in the catalog, sorted, source language excluded.
    public var targetLanguages: [String] {
        Set(strings.values.flatMap { $0.localizations?.keys.map { $0 } ?? [] })
            .subtracting([sourceLanguage]).sorted()
    }
}

/// One concrete string: either the plain value or one leaf of a variation tree.
public struct Variant: Equatable, Sendable {
    /// "" for a plain string, otherwise e.g. "plural.one" or "device.iphone".
    public var path: String
    public var state: String?
    public var value: String

    public var isPlural: Bool { path.hasPrefix("plural.") || path.contains(".plural.") }
}

extension Catalog.Localization {
    public var variants: [Variant] { flatten(prefix: "") }

    private func flatten(prefix: String) -> [Variant] {
        var out: [Variant] = []
        if let unit = stringUnit { out.append(Variant(path: prefix, state: unit.state, value: unit.value)) }
        for (kind, cases) in (variations ?? [:]).sorted(by: { $0.key < $1.key }) {
            for (name, child) in cases.sorted(by: { $0.key < $1.key }) {
                let path = prefix.isEmpty ? "\(kind).\(name)" : "\(prefix).\(kind).\(name)"
                out += child.flatten(prefix: path)
            }
        }
        return out
    }
}
