import Foundation

struct SyncProgressDisplayState: Identifiable {
    let dataType: SyncDataType
    let isSelected: Bool
    let processedText: String
    let attemptedText: String?

    var id: SyncDataType { dataType }

    init(dataType: SyncDataType, isSelected: Bool, record: SyncProgressRecord?) {
        self.init(
            dataType: dataType,
            isSelected: isSelected,
            lastFullyProcessedNightscoutDate: record?.lastFullyProcessedNightscoutDate,
            lastAttemptedFromDate: record?.lastAttemptedFromDate,
            lastAttemptedToDate: record?.lastAttemptedToDate
        )
    }

    init(
        dataType: SyncDataType,
        isSelected: Bool,
        lastFullyProcessedNightscoutDate: Date?,
        lastAttemptedFromDate: Date?,
        lastAttemptedToDate: Date?
    ) {
        self.dataType = dataType
        self.isSelected = isSelected

        if let lastFullyProcessedNightscoutDate {
            self.processedText = "Verarbeitet bis: \(Self.format(lastFullyProcessedNightscoutDate))"
        } else {
            self.processedText = "Noch kein abgeschlossener Lauf"
        }

        if let lastAttemptedFromDate, let lastAttemptedToDate {
            self.attemptedText = "Letzter Versuch: \(Self.format(lastAttemptedFromDate)) bis \(Self.format(lastAttemptedToDate))"
        } else {
            self.attemptedText = nil
        }
    }

    private static func format(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}
