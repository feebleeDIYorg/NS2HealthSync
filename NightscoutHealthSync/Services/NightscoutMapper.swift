import Foundation
import HealthKit

enum NightscoutMapper {
    static func glucoseCandidates(
        from entries: [NightscoutEntry],
        preferredUnit: NightscoutGlucoseUnit
    ) -> [HealthKitImportCandidate] {
        entries.compactMap { entry in
            guard let value = entry.sgv, value > 0, let date = entry.sampleDate else {
                return nil
            }

            let unit = storageUnit(forGlucoseValue: value, preferredUnit: preferredUnit)
            let externalID = entry.id ?? "entry-\(Int(date.timeIntervalSince1970 * 1000))-\(Int(value))"
            return HealthKitImportCandidate(
                dataType: .glucose,
                externalID: "\(externalID):glucose",
                startDate: date,
                endDate: date,
                quantity: value,
                unit: unit,
                sourceEventType: nil,
                sourceSummary: "sgv=\(value); direction=\(entry.direction ?? "unknown"); device=\(entry.device ?? "unknown")"
            )
        }
    }

    static func treatmentCandidates(
        from treatments: [NightscoutTreatment],
        selectedDataTypes: Set<SyncDataType>
    ) -> [HealthKitImportCandidate] {
        treatments.flatMap { treatment in
            var candidates: [HealthKitImportCandidate] = []

            if selectedDataTypes.contains(.carbohydrates),
               let carbs = treatment.carbs,
               carbs > 0,
               let date = treatment.createdAt {
                candidates.append(
                    HealthKitImportCandidate(
                        dataType: .carbohydrates,
                        externalID: "\(stableID(for: treatment, date: date)):carbs",
                        startDate: date,
                        endDate: date,
                        quantity: carbs,
                        unit: .gram(),
                        sourceEventType: treatment.eventType,
                        sourceSummary: "carbs=\(carbs); eventType=\(treatment.eventType ?? "unknown")"
                    )
                )
            }

            if selectedDataTypes.contains(.bolusInsulin),
               let insulin = treatment.insulin,
               insulin > 0,
               !treatment.isBasalEvent,
               let date = treatment.createdAt {
                candidates.append(
                    HealthKitImportCandidate(
                        dataType: .bolusInsulin,
                        externalID: "\(stableID(for: treatment, date: date)):bolus",
                        startDate: date,
                        endDate: date,
                        quantity: insulin,
                        unit: .internationalUnit(),
                        sourceEventType: treatment.eventType,
                        sourceSummary: "insulin=\(insulin); eventType=\(treatment.eventType ?? "unknown")"
                    )
                )
            }

            if selectedDataTypes.contains(.basalInsulin),
               let basal = deliveredBasal(for: treatment) {
                candidates.append(
                    HealthKitImportCandidate(
                        dataType: .basalInsulin,
                        externalID: "\(stableID(for: treatment, date: basal.startDate)):basal",
                        startDate: basal.startDate,
                        endDate: basal.endDate,
                        quantity: basal.units,
                        unit: .internationalUnit(),
                        sourceEventType: treatment.eventType,
                        sourceSummary: basal.summary
                    )
                )
            }

            return candidates
        }
    }

    static func deliveredBasal(for treatment: NightscoutTreatment) -> (units: Double, startDate: Date, endDate: Date, summary: String)? {
        guard treatment.isBasalEvent, let startDate = treatment.createdAt else {
            return nil
        }

        let durationMinutes = max(treatment.duration ?? 0, 0)
        let endDate = durationMinutes > 0
            ? startDate.addingTimeInterval(durationMinutes * 60)
            : startDate

        if let insulin = treatment.insulin, insulin > 0 {
            return (
                insulin,
                startDate,
                endDate,
                "basalInsulin=\(insulin); duration=\(durationMinutes); eventType=\(treatment.eventType ?? "unknown")"
            )
        }

        guard durationMinutes > 0 else {
            return nil
        }

        guard let unitsPerHour = treatment.absolute ?? treatment.rate, unitsPerHour > 0 else {
            return nil
        }

        let deliveredUnits = unitsPerHour * durationMinutes / 60
        guard deliveredUnits > 0 else {
            return nil
        }

        return (
            deliveredUnits,
            startDate,
            endDate,
            "basalRate=\(unitsPerHour); duration=\(durationMinutes); eventType=\(treatment.eventType ?? "unknown")"
        )
    }

    private static func storageUnit(forGlucoseValue value: Double, preferredUnit: NightscoutGlucoseUnit) -> HKUnit {
        if preferredUnit == .millimolesPerLiter && value < 25 {
            return .nightscoutMillimolesPerLiter
        }
        return .nightscoutMilligramsPerDeciliter
    }

    private static func stableID(for treatment: NightscoutTreatment, date: Date) -> String {
        treatment.id ?? "treatment-\(Int(date.timeIntervalSince1970 * 1000))-\(treatment.eventType ?? "unknown")"
    }
}
