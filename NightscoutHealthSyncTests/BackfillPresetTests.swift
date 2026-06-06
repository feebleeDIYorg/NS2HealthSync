import Foundation
import Testing
@testable import NightscoutHealthSync

struct BackfillPresetTests {
    @Test
    func includesSpecifiedFixedPresets() {
        let titles = BackfillPreset.allCases.map(\.title)

        #expect(titles.contains("Seit letztem Sync"))
        #expect(titles.contains("24 Stunden"))
        #expect(titles.contains("48 Stunden"))
        #expect(titles.contains("7 Tage"))
        #expect(titles.contains("30 Tage"))
        #expect(titles.contains("90 Tage"))
        #expect(titles.contains("1 Jahr"))
        #expect(titles.contains("Zeitraum"))
        #expect(titles.contains("Alles"))
    }

    @Test
    func calculatesFortyEightHourInterval() throws {
        let now = try #require(ISO8601DateFormatter().date(from: "2026-06-06T12:00:00Z"))
        let interval = BackfillPreset.last48Hours.interval(
            now: now,
            customStart: now,
            customEnd: now
        )

        #expect(interval.start.timeIntervalSince(now) == -172_800)
        #expect(interval.end == now)
    }

    @Test
    func normalizesCustomIntervalOrder() throws {
        let start = try #require(ISO8601DateFormatter().date(from: "2026-06-06T12:00:00Z"))
        let end = try #require(ISO8601DateFormatter().date(from: "2026-06-01T12:00:00Z"))

        let interval = BackfillPreset.custom.interval(now: start, customStart: start, customEnd: end)

        #expect(interval.start == end)
        #expect(interval.end == start)
    }

    @Test
    func allAvailableStartsAtUnixEpoch() throws {
        let now = try #require(ISO8601DateFormatter().date(from: "2026-06-06T12:00:00Z"))
        let interval = BackfillPreset.allAvailable.interval(
            now: now,
            customStart: now,
            customEnd: now
        )

        #expect(interval.start == Date(timeIntervalSince1970: 0))
        #expect(interval.end == now)
    }

    @Test
    func sinceLastSyncUsesProgressDrivenSyncPathPlaceholderInterval() throws {
        let now = try #require(ISO8601DateFormatter().date(from: "2026-06-06T12:00:00Z"))
        let interval = BackfillPreset.sinceLastSync.interval(
            now: now,
            customStart: Date(timeIntervalSince1970: 0),
            customEnd: Date(timeIntervalSince1970: 1)
        )

        #expect(interval.start == now)
        #expect(interval.end == now)
    }
}
