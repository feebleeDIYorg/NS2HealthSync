import Foundation
import Testing
@testable import NightscoutHealthSync

struct GapWindowResolverTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let hour: TimeInterval = 3_600

    @Test
    func continuesFromStoredProgressWithOverlap() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: now.addingTimeInterval(-5 * hour),
            latestOwnHealthSampleStart: now.addingTimeInterval(-5 * hour),
            lastImportedSampleMissing: false,
            now: now
        )

        #expect(resolution.reason == .progress)
        #expect(resolution.window.start == now.addingTimeInterval(-5 * hour - 1_800))
        #expect(resolution.window.end == now)
        #expect(!resolution.resetsProgress)
    }

    @Test
    func usesInitialWindowWithoutProgressAndOwnHealthData() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: nil,
            latestOwnHealthSampleStart: nil,
            lastImportedSampleMissing: false,
            now: now
        )

        #expect(resolution.reason == .initial)
        #expect(resolution.window.start == now.addingTimeInterval(-12 * hour))
    }

    @Test
    func resumesFromOwnHealthDataAfterReinstall() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: nil,
            latestOwnHealthSampleStart: now.addingTimeInterval(-72 * hour),
            lastImportedSampleMissing: false,
            now: now
        )

        #expect(resolution.reason == .resumedFromHealth)
        #expect(resolution.window.start == now.addingTimeInterval(-72 * hour - 1_800))
    }

    @Test
    func resetsToLatestRemainingOwnSampleWhenImportedDataWasDeleted() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: now.addingTimeInterval(-1 * hour),
            latestOwnHealthSampleStart: now.addingTimeInterval(-48 * hour),
            lastImportedSampleMissing: true,
            now: now
        )

        #expect(resolution.reason == .healthDataMissing)
        #expect(resolution.resetsProgress)
        #expect(resolution.window.start == now.addingTimeInterval(-48 * hour - 1_800))
    }

    @Test
    func resetsToInitialWindowWhenAllOwnDataWasDeleted() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: now.addingTimeInterval(-1 * hour),
            latestOwnHealthSampleStart: nil,
            lastImportedSampleMissing: true,
            now: now
        )

        #expect(resolution.reason == .healthDataMissing)
        #expect(resolution.window.start == now.addingTimeInterval(-12 * hour))
    }

    @Test
    func neverMovesStartLaterThanStoredProgressOnReset() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: now.addingTimeInterval(-30 * hour),
            latestOwnHealthSampleStart: nil,
            lastImportedSampleMissing: true,
            now: now
        )

        #expect(resolution.window.start == now.addingTimeInterval(-30 * hour - 1_800))
    }

    @Test
    func ignoresFutureDatesAndKeepsValidInterval() {
        let resolution = GapWindowResolver.resolve(
            lastProcessed: now.addingTimeInterval(10 * hour),
            latestOwnHealthSampleStart: nil,
            lastImportedSampleMissing: false,
            now: now
        )

        #expect(resolution.window.start == now)
        #expect(resolution.window.end == now)
    }
}
