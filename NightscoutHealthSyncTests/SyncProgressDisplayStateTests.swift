import Foundation
import Testing
@testable import NightscoutHealthSync

struct SyncProgressDisplayStateTests {
    @Test
    func missingProgressRecordShowsEmptyCompletedState() {
        let state = SyncProgressDisplayState(
            dataType: .glucose,
            isSelected: true,
            record: nil
        )

        #expect(state.dataType == .glucose)
        #expect(state.isSelected)
        #expect(state.processedText == "Noch kein abgeschlossener Lauf")
        #expect(state.attemptedText == nil)
    }

    @Test
    func completedProgressDateIsFormatted() throws {
        let processedAt = try #require(ISO8601DateFormatter().date(from: "2026-06-06T12:00:00Z"))

        let state = SyncProgressDisplayState(
            dataType: .carbohydrates,
            isSelected: true,
            lastFullyProcessedNightscoutDate: processedAt,
            lastAttemptedFromDate: nil,
            lastAttemptedToDate: nil
        )

        #expect(state.processedText == "Verarbeitet bis: \(processedAt.formatted(date: .abbreviated, time: .shortened))")
        #expect(state.attemptedText == nil)
    }

    @Test
    func attemptedWindowIsFormattedWhenBothDatesExist() throws {
        let attemptedFrom = try #require(ISO8601DateFormatter().date(from: "2026-06-06T10:00:00Z"))
        let attemptedTo = try #require(ISO8601DateFormatter().date(from: "2026-06-06T12:00:00Z"))

        let state = SyncProgressDisplayState(
            dataType: .bolusInsulin,
            isSelected: false,
            lastFullyProcessedNightscoutDate: nil,
            lastAttemptedFromDate: attemptedFrom,
            lastAttemptedToDate: attemptedTo
        )

        #expect(state.isSelected == false)
        #expect(state.processedText == "Noch kein abgeschlossener Lauf")
        #expect(
            state.attemptedText ==
                "Letzter Versuch: \(attemptedFrom.formatted(date: .abbreviated, time: .shortened)) bis \(attemptedTo.formatted(date: .abbreviated, time: .shortened))"
        )
    }

    @Test
    func incompleteAttemptWindowIsIgnored() throws {
        let attemptedFrom = try #require(ISO8601DateFormatter().date(from: "2026-06-06T10:00:00Z"))

        let state = SyncProgressDisplayState(
            dataType: .basalInsulin,
            isSelected: true,
            lastFullyProcessedNightscoutDate: nil,
            lastAttemptedFromDate: attemptedFrom,
            lastAttemptedToDate: nil
        )

        #expect(state.processedText == "Noch kein abgeschlossener Lauf")
        #expect(state.attemptedText == nil)
    }
}
