/// A printf-style format specifier such as `%@`, `%lld` or `%2$.1f`.
public struct Placeholder: Equatable, Hashable, Sendable, CustomStringConvertible {
    public enum Kind: String, Sendable, Comparable {
        case object, integer, unsigned, double, char, cString, pointer
        public static func < (a: Kind, b: Kind) -> Bool { a.rawValue < b.rawValue }
    }

    /// 1-based argument position (explicit `n$`, or counted left to right).
    public var position: Int
    public var kind: Kind
    /// The text as written, for messages.
    public var spec: String
    public var description: String { spec }

    /// Two specifiers are compatible when they consume the same kind of argument:
    /// `%d` and `%lld` both take an integer, `%f` and `%.2f` both take a double.
    public func isCompatible(with other: Placeholder) -> Bool { kind == other.kind }
}

public enum Placeholders {
    /// Parses every specifier in `text`. `%%` is a literal percent sign and is skipped.
    public static func parse(_ text: String) -> [Placeholder] {
        var result: [Placeholder] = []
        let chars = Array(text)
        var i = 0, next = 1
        while i < chars.count {
            guard chars[i] == "%" else { i += 1; continue }
            let start = i
            i += 1
            guard i < chars.count else { break }
            if chars[i] == "%" { i += 1; continue }

            // Optional positional index: digits followed by `$`.
            var position: Int?
            var j = i, digits = ""
            while j < chars.count, chars[j].isNumber { digits.append(chars[j]); j += 1 }
            if j < chars.count, chars[j] == "$", let n = Int(digits) { position = n; i = j + 1 }

            // Flags, width, precision.
            while i < chars.count, "-+ #0'".contains(chars[i]) { i += 1 }
            while i < chars.count, chars[i].isNumber || chars[i] == "*" { i += 1 }
            if i < chars.count, chars[i] == "." {
                i += 1
                while i < chars.count, chars[i].isNumber || chars[i] == "*" { i += 1 }
            }
            // Length modifiers.
            while i < chars.count, "hlqLzjt".contains(chars[i]) { i += 1 }
            guard i < chars.count, let kind = kind(of: chars[i]) else { continue }
            i += 1
            let pos = position ?? next
            if position == nil { next += 1 }
            result.append(Placeholder(position: pos, kind: kind, spec: String(chars[start..<i])))
        }
        return result
    }

    private static func kind(of c: Character) -> Placeholder.Kind? {
        switch c {
        case "@": .object
        case "d", "i": .integer
        case "u", "x", "X", "o": .unsigned
        case "f", "F", "e", "E", "g", "G", "a", "A": .double
        case "c", "C": .char
        case "s", "S": .cString
        case "p": .pointer
        default: nil
        }
    }

    /// Placeholders keyed by argument position.
    public static func byPosition(_ list: [Placeholder]) -> [Int: Placeholder] {
        Dictionary(list.map { ($0.position, $0) }, uniquingKeysWith: { a, _ in a })
    }
}
