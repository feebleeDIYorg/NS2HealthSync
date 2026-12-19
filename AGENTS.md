# Repository Guidelines

## Project Overview

NightscoutHealthSync is an iOS 18 SwiftUI app that imports Nightscout glucose, carbohydrate, bolus insulin, and basal insulin data into Apple Health. It uses HealthKit for authorization/import, SwiftData for logs/statistics/import records, BackgroundTasks for automatic refresh/processing, and Swift Testing for unit tests.

The user-facing app copy is mostly German. Keep new UI labels, log messages, and localized errors consistent with that tone unless the surrounding file is already English.

## Structure

- `project.yml` is the XcodeGen source of truth for targets, build settings, entitlements, Info.plist entries, and resources. The `.xcodeproj` is not committed; CI generates it.
- `Config/*.xcconfig` derives the bundle ID (`com.$(DEVELOPMENT_TEAM).NS2Health`) and background task identifiers from the team ID. Do not hard-code bundle or task identifiers in Swift; read them via `AppConstants`.
- `fastlane/` and `.github/workflows/` build and upload to TestFlight (structure follows the Trio/Loop forks).
- `NightscoutHealthSync/App` contains the app entry point and app-level setup.
- `NightscoutHealthSync/Views` contains SwiftUI screens and tab navigation.
- `NightscoutHealthSync/Services` contains Nightscout networking, HealthKit import, sync orchestration, settings/keychain, logging, mapping, and background scheduling.
- `NightscoutHealthSync/Models` contains SwiftData models and shared app types.
- `NightscoutHealthSync/Intents` contains the App Intent used for Shortcuts-triggered sync.
- `NightscoutHealthSyncTests` contains Swift Testing tests.

## Commands

- Regenerate the Xcode project after changing `project.yml`:
  `xcodegen generate`
- List schemes:
  `xcodebuild -list -project NightscoutHealthSync.xcodeproj`
- Run tests from the command line when a simulator runtime is healthy:
  `xcodebuild test -project NightscoutHealthSync.xcodeproj -scheme NightscoutHealthSync -destination 'platform=iOS Simulator,name=iPhone 16'`

If simulator access fails locally, check Xcode/CoreSimulator state before assuming the project is broken. At initialization time, scheme listing succeeded but CoreSimulator reported an out-of-date framework and unavailable simulator services.

## Coding Conventions

- Prefer existing SwiftUI, SwiftData, and `@MainActor` patterns over introducing new frameworks.
- Keep sync behavior idempotent. `HealthKitImportCandidate.externalKey`, payload hashes, and `ImportedSampleRecord` are central to duplicate detection/correction.
- Preserve HealthKit protected-data handling. Sync may return `.deferred` or `.partial` when protected health data becomes unavailable.
- Preserve automated gap-closing semantics. Sync progress is tracked per data type and must only advance after the relevant Nightscout window or chunk was fully processed. `GapWindowResolver` decides the start of each window; it may only consult samples written by this app, never other sources.
- Use `NightscoutMapper` for Nightscout-to-HealthKit candidate conversion and add mapper tests for new treatment or entry behavior.
- Keep credentials in `KeychainService`/`SettingsStore`; do not log raw secrets. Use `Redactor` patterns for sensitive details.
- Keep Nightscout URL normalization and auth behavior in `NightscoutClient`.
- When changing background behavior, update both `project.yml` task identifiers/modes and `BackgroundSyncScheduler`/app registration as needed.

## Testing Guidance

- Add focused Swift Testing coverage in `NightscoutHealthSyncTests` for mapper logic, payload hashing, URL/auth edge cases, and any pure sync helpers.
- HealthKit and background task behavior often needs device/simulator validation in addition to unit tests.
- After changing `project.yml`, regenerate the `.xcodeproj` locally; do not commit it.
