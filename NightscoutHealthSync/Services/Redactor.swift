import Foundation

enum Redactor {
    static func redact(_ value: String?) -> String? {
        guard var value else { return nil }
        value = value.replacingOccurrences(
            of: #"(?i)(api[_-]?secret|token|access[_-]?token)=([^&\s]+)"#,
            with: "$1=<redacted>",
            options: .regularExpression
        )
        value = value.replacingOccurrences(
            of: #"(?i)(api-secret|authorization):\s*([^\n\r]+)"#,
            with: "$1: <redacted>",
            options: .regularExpression
        )
        return value
    }
}
