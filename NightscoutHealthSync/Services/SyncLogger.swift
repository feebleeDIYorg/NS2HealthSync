import Foundation
import SwiftData

@MainActor
struct SyncLogger {
    let modelContext: ModelContext

    func log(_ level: SyncLogLevel, category: String, _ message: String, details: String? = nil) {
        let entry = SyncLogEntry(
            level: level,
            category: category,
            message: message,
            details: Redactor.redact(details)
        )
        modelContext.insert(entry)
        try? modelContext.save()
    }
}
