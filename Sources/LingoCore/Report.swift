import Foundation

public enum Report {
    public static func text(_ issues: [Finding], file: String) -> String {
        if issues.isEmpty { return "✓ \(file): no problems found" }
        var lines = issues.map { i in
            "\(i.severity == .error ? "error" : "warning"): [\(i.rule.rawValue)] \"\(i.key)\" \(i.message)"
        }
        let errors = issues.filter { $0.severity == .error }.count
        lines.append("\n\(file): \(errors) error\(errors == 1 ? "" : "s"), \(issues.count - errors) warning\(issues.count - errors == 1 ? "" : "s")")
        return lines.joined(separator: "\n")
    }

    /// GitHub Actions workflow commands, so problems show up as annotations on the pull request.
    public static func github(_ issues: [Finding], file: String) -> String {
        issues.map { i in
            "::\(i.severity.rawValue) file=\(file),title=\(i.rule.rawValue)::\(escape("\"\(i.key)\" \(i.message)"))"
        }.joined(separator: "\n")
    }

    public static func json(_ issues: [Finding]) -> String {
        let objects: [[String: String]] = issues.map { i in
            var o = ["severity": i.severity.rawValue, "rule": i.rule.rawValue, "key": i.key, "message": i.message]
            o["language"] = i.language
            return o
        }
        let data = (try? JSONSerialization.data(withJSONObject: objects, options: [.prettyPrinted, .sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    public static func coverage(_ rows: [Coverage]) -> String {
        let width = 24
        return rows.map { row in
            let filled = Int((row.percent / 100 * Double(width)).rounded())
            let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: width - filled)
            return "\(row.language.padding(toLength: 8, withPad: " ", startingAt: 0)) \(bar) \(String(format: "%5.1f", row.percent))%  \(row.translated)/\(row.total)"
        }.joined(separator: "\n")
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "%", with: "%25").replacingOccurrences(of: "\r", with: "%0D").replacingOccurrences(of: "\n", with: "%0A")
    }
}
