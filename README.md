# NS2Health – Nightscout Health Sync

iOS-App, die Glukose-, Kohlenhydrat-, Bolus- und Basaldaten aus einem Nightscout-Server in
Apple Health importiert: manuell, per Backfill über einen Zeitraum, automatisch im Hintergrund
oder über Kurzbefehle.

> **Kein Medizinprodukt.** Die App bewertet keine Therapieentscheidungen, gibt keine
> Dosierempfehlungen und verändert keine Nightscout-Daten.

- **Lückenschluss:** Pro Datentyp merkt sich die App, bis wann Nightscout-Daten vollständig
  importiert sind, und holt beim nächsten Lauf alles ab dort nach (30 Minuten Überlappung,
  Blöcke von max. 14 Tagen, Fortschritt wird nach jedem Block gespeichert). Zusätzlich wird mit
  den *eigenen* Einträgen in Apple Health abgeglichen: Nach einer Neuinstallation geht es beim
  letzten eigenen Eintrag weiter, und in Health gelöschte Importe werden erneut importiert.
  Einträge anderer Apps (z. B. Trio, Dexcom) verschieben die Marke nicht.
- **Duplikatschutz** über externe IDs, Payload-Hashes und eine Ähnlichkeitsprüfung gegen
  vorhandene Health-Einträge.
- **Lokale Logs** mit CSV-Export, keine Analytics.
- Verteilung über **TestFlight**, gebaut ausschließlich über **GitHub Actions**.

Die vollständige Produktbeschreibung steht in [product-spec.md](product-spec.md).

## Aufbau

| Pfad | Inhalt |
|---|---|
| `NightscoutHealthSync` | SwiftUI-App (App, Views, Services, Models, Intents, Resources) |
| `NightscoutHealthSyncTests` | Unit-Tests (Swift Testing) |
| `project.yml` | XcodeGen-Projektbeschreibung, das Xcode-Projekt wird daraus erzeugt |
| `Config` | xcconfig-Dateien (Bundle-ID aus der Team-ID, Versionsnummer) |
| `fastlane`, `.github/workflows` | Signierung und TestFlight-Upload, Aufbau wie in den Forks der OS-Community (Trio, Loop) |

## Build über GitHub Actions

Die Secrets `TEAMID`, `FASTLANE_KEY_ID`, `FASTLANE_ISSUER_ID`, `FASTLANE_KEY`, `GH_PAT` und
`MATCH_PASSWORD` kommen aus den Organisations-Secrets. Signiert wird mit dem bestehenden Repo
`Match-Secrets` (fastlane match).

Einmalige Einrichtung:

1. Workflow **1. Validate Secrets** ausführen.
2. Workflow **2. Add Identifiers** ausführen. Legt die Bundle-ID `com.<TEAMID>.NS2Health` mit
   der Capability HealthKit an.
3. In [App Store Connect](https://appstoreconnect.apple.com) eine App mit der Bundle-ID
   `com.<TEAMID>.NS2Health` anlegen und eine interne Testgruppe einrichten.
4. Workflow **3. Create Certificates** ausführen.
5. Workflow **4. Build NS2Health** ausführen.

Danach baut **4. Build NS2Health Auto** jeden Sonntag, wenn es neue Commits auf `main` gibt,
und am 2. Sonntag im Monat in jedem Fall. Abschalten über die Repo-Variablen
`BUILD_ON_NEW_COMMITS=false` bzw. `SCHEDULED_BUILD=false`.

Das gemeinsame Verteilungszertifikat wird hier nie widerrufen. Läuft es ab, wird es zentral im
Loop-Fork erneuert, danach hier Workflow 3 erneut ausführen.

## Lokal entwickeln (optional)

```sh
brew install xcodegen
echo "DEVELOPMENT_TEAM = <TEAMID>" > Config/NS2HealthConfig.local.xcconfig
xcodegen generate
open NightscoutHealthSync.xcodeproj
```
