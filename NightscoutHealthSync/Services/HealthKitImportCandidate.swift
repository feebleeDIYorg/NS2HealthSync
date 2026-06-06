import Foundation
import HealthKit

struct HealthKitImportCandidate {
    let dataType: SyncDataType
    let externalID: String
    let startDate: Date
    let endDate: Date
    let quantity: Double
    let unit: HKUnit
    let sourceEventType: String?
    let sourceSummary: String

    var externalKey: String {
        "\(dataType.rawValue):\(externalID)"
    }

    var payloadHash: String {
        PayloadHasher.sha256Hex([
            dataType.rawValue,
            externalID,
            String(startDate.timeIntervalSince1970),
            String(endDate.timeIntervalSince1970),
            String(quantity),
            sourceSummary
        ].joined(separator: "|"))
    }

    var quantityTypeIdentifier: HKQuantityTypeIdentifier {
        switch dataType {
        case .glucose:
            .bloodGlucose
        case .carbohydrates:
            .dietaryCarbohydrates
        case .bolusInsulin, .basalInsulin:
            .insulinDelivery
        }
    }

    var quantityType: HKQuantityType {
        guard let type = HKQuantityType.quantityType(forIdentifier: quantityTypeIdentifier) else {
            preconditionFailure("HealthKit type unavailable: \(quantityTypeIdentifier.rawValue)")
        }
        return type
    }

    var duplicateWindow: TimeInterval {
        switch dataType {
        case .glucose:
            150
        case .carbohydrates:
            300
        case .bolusInsulin, .basalInsulin:
            300
        }
    }

    var quantityTolerance: Double {
        switch dataType {
        case .glucose:
            0.2
        case .carbohydrates:
            0.1
        case .bolusInsulin, .basalInsulin:
            0.01
        }
    }

    var insulinDeliveryReason: HKInsulinDeliveryReason? {
        switch dataType {
        case .bolusInsulin:
            .bolus
        case .basalInsulin:
            .basal
        case .glucose, .carbohydrates:
            nil
        }
    }

    func makeSample() -> HKQuantitySample {
        var metadata: [String: Any] = [
            HKMetadataKeyExternalUUID: externalID,
            HKMetadataKeyWasUserEntered: false,
            "NightscoutDataType": dataType.rawValue,
            "NightscoutPayloadHash": payloadHash,
            "NightscoutImportedAt": Date(),
            "NightscoutSourceSummary": sourceSummary
        ]

        if let sourceEventType {
            metadata["NightscoutEventType"] = sourceEventType
        }
        if let insulinDeliveryReason {
            metadata[HKMetadataKeyInsulinDeliveryReason] = insulinDeliveryReason.rawValue
        }

        return HKQuantitySample(
            type: quantityType,
            quantity: HKQuantity(unit: unit, doubleValue: quantity),
            start: startDate,
            end: endDate,
            metadata: metadata
        )
    }
}

extension HKUnit {
    static var nightscoutMilligramsPerDeciliter: HKUnit {
        HKUnit.gramUnit(with: .milli).unitDivided(by: HKUnit.literUnit(with: .deci))
    }

    static var nightscoutMillimolesPerLiter: HKUnit {
        HKUnit.moleUnit(with: .milli, molarMass: HKUnitMolarMassBloodGlucose)
            .unitDivided(by: HKUnit.liter())
    }
}
