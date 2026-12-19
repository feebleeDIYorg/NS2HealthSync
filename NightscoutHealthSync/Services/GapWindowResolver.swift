import Foundation

/// Bestimmt, ab wann der Lückenschluss für einen Datentyp Nightscout-Daten laden muss.
///
/// Grundlage ist der gespeicherte Fortschritt (`SyncProgressRecord`). Zusätzlich wird geprüft,
/// was in Apple Health tatsächlich noch von dieser App vorhanden ist:
/// - Fehlt der Fortschritt (z. B. nach einer Neuinstallation), wird ab dem jüngsten eigenen
///   Health-Eintrag fortgesetzt statt nur das Initialfenster zu laden.
/// - Fehlt der zuletzt importierte Eintrag in Health (vom Nutzer gelöscht), wird die Marke auf den
///   jüngsten noch vorhandenen eigenen Eintrag zurückgesetzt, damit die Daten erneut importiert werden.
///
/// Einträge anderer Apps (z. B. Trio, Dexcom) werden bewusst nicht berücksichtigt.
enum GapWindowResolver {
    enum Reason: Equatable {
        /// Fortsetzung ab gespeichertem Fortschritt.
        case progress
        /// Kein Fortschritt gespeichert, Fortsetzung ab jüngstem eigenen Health-Eintrag.
        case resumedFromHealth
        /// Kein Fortschritt und keine eigenen Health-Einträge: Initialfenster.
        case initial
        /// Zuletzt importierter Eintrag fehlt in Health, Marke wurde zurückgesetzt.
        case healthDataMissing
    }

    struct Resolution: Equatable {
        let window: DateInterval
        let reason: Reason

        /// Muss der gespeicherte Fortschritt auf den Fensterbeginn zurückgesetzt werden?
        var resetsProgress: Bool {
            reason == .healthDataMissing
        }
    }

    static let defaultInitialWindow: TimeInterval = 12 * 60 * 60
    static let defaultSafetyOverlap: TimeInterval = 30 * 60

    /// - Parameters:
    ///   - lastProcessed: Gespeicherter Fortschritt (`lastFullyProcessedNightscoutDate`).
    ///   - latestOwnHealthSampleStart: Beginn des jüngsten Eintrags dieser App in Apple Health.
    ///   - lastImportedSampleMissing: `true`, wenn der zuletzt importierte Eintrag laut eigener
    ///     Datenbank nicht mehr in Apple Health vorhanden ist.
    static func resolve(
        lastProcessed: Date?,
        latestOwnHealthSampleStart: Date?,
        lastImportedSampleMissing: Bool,
        now: Date,
        initialWindow: TimeInterval = defaultInitialWindow,
        safetyOverlap: TimeInterval = defaultSafetyOverlap
    ) -> Resolution {
        let initialStart = now.addingTimeInterval(-initialWindow)

        func resolution(_ start: Date, _ reason: Reason) -> Resolution {
            Resolution(window: DateInterval(start: min(start, now), end: now), reason: reason)
        }

        guard let lastProcessed else {
            if let latestOwnHealthSampleStart {
                return resolution(latestOwnHealthSampleStart.addingTimeInterval(-safetyOverlap), .resumedFromHealth)
            }
            return resolution(initialStart, .initial)
        }

        let progressStart = lastProcessed.addingTimeInterval(-safetyOverlap)

        if lastImportedSampleMissing {
            let healthAnchor = latestOwnHealthSampleStart.map { $0.addingTimeInterval(-safetyOverlap) } ?? initialStart
            return resolution(min(healthAnchor, progressStart), .healthDataMissing)
        }

        return resolution(progressStart, .progress)
    }
}
