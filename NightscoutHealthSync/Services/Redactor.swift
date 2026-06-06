import Foundation

enum Redactor {
    static func redact(_ value: String?) -> String? {
        guard var value else { return nil }
        value = value.replacingOccurrences(
            of: #"(?i)\b(api[_-]?secret|api-secret|token|access[_-]?token)\s*=\s*([^&\s]+)"#,
            with: "$1=<redacted>",
            options: .regularExpression
        )
        value = value.replacingOccurrences(
            of: #"(?i)\b(api[_-]?secret|api-secret|authorization|token|access[_-]?token):\s*([^\n\r]+)"#,
            with: "$1: <redacted>",
            options: .regularExpression
        )
        return value
    }
}
