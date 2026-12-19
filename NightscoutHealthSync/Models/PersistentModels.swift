import Foundation
import SwiftData

@Model
final class SyncLogEntry {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var levelRaw: String
    var category: String
    var message: String
    var details: String?

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        level: SyncLogLevel,
        category: String,
        message: String,
        details: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.levelRaw = level.rawValue
        self.category = category
        self.message = message
        self.details = details
    }

    var level: SyncLogLevel {
        SyncLogLevel(rawValue: levelRaw) ?? .info
    }
}

@Model
final class SyncStatistic {
    @Attribute(.unique) var id: UUID
    var startedAt: Date
    var endedAt: Date
    var triggerRaw: String
    var statusRaw: String
    var glucoseImported: Int
    var carbsImported: Int
    var bolusImported: Int
    var basalImported: Int
    var skippedDuplicates: Int
    var correctedEntries: Int
    var failedEntries: Int

    init(
        id: UUID = UUID(),
        startedAt: Date,
        endedAt: Date,
        trigger: SyncTrigger,
        result: SyncRunResult
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.triggerRaw = trigger.rawValue
        self.statusRaw = result.status.rawValue
        self.glucoseImported = result.glucoseImported
        self.carbsImported = result.carbsImported
        self.bolusImported = result.bolusImported
        self.basalImported = result.basalImported
        self.skippedDuplicates = result.skippedDuplicates
        self.correctedEntries = result.correctedEntries
        self.failedEntries = result.failedEntries
    }

    var trigger: SyncTrigger {
        SyncTrigger(rawValue: triggerRaw) ?? .manual
    }

    var status: SyncRunStatus {
        SyncRunStatus(rawValue: statusRaw) ?? .success
    }

    var totalImported: Int {
        glucoseImported + carbsImported + bolusImported + basalImported
    }
}

@Model
final class ImportedSampleRecord {
    @Attribute(.unique) var externalKey: String
    var externalID: String
    var dataTypeRaw: String
    var healthKitUUIDString: String?
    var startDate: Date
    var endDate: Date
    var quantity: Double
    var payloadHash: String
    var createdAt: Date
    var updatedAt: Date

    init(
        externalID: String,
        dataType: SyncDataType,
        healthKitUUID: UUID?,
        startDate: Date,
        endDate: Date,
        quantity: Double,
        payloadHash: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.externalKey = "\(dataType.rawValue):\(externalID)"
        self.externalID = externalID
        self.dataTypeRaw = dataType.rawValue
        self.healthKitUUIDString = healthKitUUID?.uuidString
        self.startDate = startDate
        self.endDate = endDate
        self.quantity = quantity
        self.payloadHash = payloadHash
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var dataType: SyncDataType {
        SyncDataType(rawValue: dataTypeRaw) ?? .glucose
    }
}

@Model
final class SyncProgressRecord {
    @Attribute(.unique) var dataTypeRaw: String
    var lastFullyProcessedNightscoutDate: Date?
    var lastAttemptedFromDate: Date?
    var lastAttemptedToDate: Date?
    var lastSuccessfulRunAt: Date?
    var updatedAt: Date

    init(
        dataType: SyncDataType,
        lastFullyProcessedNightscoutDate: Date? = nil,
        lastAttemptedFromDate: Date? = nil,
        lastAttemptedToDate: Date? = nil,
        lastSuccessfulRunAt: Date? = nil,
        updatedAt: Date = Date()
    ) {
        self.dataTypeRaw = dataType.rawValue
        self.lastFullyProcessedNightscoutDate = lastFullyProcessedNightscoutDate
        self.lastAttemptedFromDate = lastAttemptedFromDate
        self.lastAttemptedToDate = lastAttemptedToDate
        self.lastSuccessfulRunAt = lastSuccessfulRunAt
        self.updatedAt = updatedAt
    }

    var dataType: SyncDataType {
        SyncDataType(rawValue: dataTypeRaw) ?? .glucose
    }
}
