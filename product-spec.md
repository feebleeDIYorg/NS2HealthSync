# NightscoutHealthSync Product Specification

Stand: 2026-06-06  
Produktversion laut Projektkonfiguration: 0.1.0  
Plattform: iOS 18, SwiftUI, SwiftData, HealthKit, BackgroundTasks

## 1. Produktzusammenfassung

NightscoutHealthSync ist eine iOS-App, die Glukose-, Kohlenhydrat-, Bolusinsulin- und Basalinsulindaten aus einem Nightscout-Server in Apple Health importiert. Das Produkt richtet sich an Menschen, die Nightscout als Diabetes-Datenquelle nutzen und Apple Health als lokale Gesundheitsdatenablage aktuell halten möchten.

Der Kernwert der App ist ein verlässlicher, datenschutzfreundlicher und möglichst duplikatfreier Import. Nutzerinnen und Nutzer sollen Nightscout einmal verbinden, Apple-Health-Berechtigungen erteilen und danach manuell, per Backfill, automatisch im Hintergrund oder über Kurzbefehle synchronisieren können.

Die App ist kein medizinisches Entscheidungs- oder Dosierungssystem. Sie bewertet keine Therapieentscheidungen, gibt keine Insulinempfehlungen und verändert keine Nightscout-Daten. Sie überträgt vorhandene Daten in Apple Health und protokolliert lokale Sync-Ergebnisse.

## 2. Problemstellung

Viele Nightscout-Nutzerinnen und -Nutzer möchten ihre Diabetesdaten auch in Apple Health sehen, ohne Werte manuell übertragen zu müssen. Manuelle Übertragung ist langsam, fehleranfällig und erzeugt leicht doppelte oder inkonsistente Einträge.

Apple Health schützt Gesundheitsdaten stark. Eine zuverlässige Sync-App muss deshalb mit Berechtigungen, Gerätesperre, geschützten Daten, lokalen Duplikaten, Hintergrundlimits und sensiblen Zugangsdaten sorgfältig umgehen.

NightscoutHealthSync löst dieses Problem durch:

- Nightscout-Verbindung mit API Secret oder Access Token.
- HealthKit-Schreibzugriff für Blutglukose, Kohlenhydrate und Insulinabgabe.
- Manuelle Synchronisierung und Backfill über wählbare Zeiträume.
- Automatische Aktualisierung über iOS BackgroundTasks.
- Shortcuts-Integration für nutzergesteuerte Automatisierung.
- Automatisiertes Nachholen von Datenlücken zwischen dem zuletzt erfolgreich importierten Zeitraum und aktuellen Nightscout-Daten.
- Idempotente Importlogik mit externen IDs, Payload-Hashes und HealthKit-Duplikaterkennung.
- Lokale Logs und Statistiken ohne Analytics oder externes Tracking.

## 3. Zielgruppen

### Primäre Zielgruppe

Nightscout-Nutzerinnen und -Nutzer mit iPhone, die ihre Nightscout-Daten in Apple Health verfügbar machen möchten. Sie kennen ihre Nightscout-URL und besitzen ein gültiges API Secret oder Access Token.

### Sekundäre Zielgruppe

Technisch versierte Betroffene, Eltern, Betreuungspersonen oder Power-User, die regelmäßige automatische Synchronisierung, Backfills und Kurzbefehle nutzen möchten.

### Nicht-Zielgruppen

- Personen ohne Nightscout-Server.
- Nutzerinnen und Nutzer, die medizinische Therapieempfehlungen erwarten.
- Teams, die Multi-User-Cloud-Synchronisierung, Web-Dashboards oder zentrale Administration benötigen.

## 4. Produktziele

### Muss-Ziele

- Nightscout sicher verbinden und Authentifizierung prüfen.
- Apple-Health-Berechtigungen für ausgewählte Datentypen anfordern.
- Glukose, Kohlenhydrate, Bolusinsulin und Basalinsulin aus Nightscout lesen.
- Daten korrekt in HealthKit-Typen und Einheiten umwandeln.
- Doppelte HealthKit-Einträge vermeiden.
- Vom Produkt selbst importierte geänderte Datensätze korrigieren können.
- Syncs lokal protokollieren und als CSV exportierbar machen.
- Hintergrund- und Shortcut-Sync unterstützen.
- Automatisch erkannte Sync-Lücken regelmäßig schließen, damit der Datenbestand in Apple Health ohne manuelle Eingriffe aktuell bleibt.
- Zugangsdaten ausschließlich lokal und geschützt speichern.

### Soll-Ziele

- Sync-Status und letzte Vorgänge schnell verständlich anzeigen.
- Nutzerinnen und Nutzer bei gesperrten HealthKit-Daten nicht mit harten Fehlern blockieren, sondern Syncs verschieben oder teilweise abschließen.
- Deutsche UI-Texte konsistent, ruhig und sachlich halten.
- Debugging ermöglichen, ohne sensible Zugangsdaten in Logs zu schreiben.

### Kann-Ziele

- Bessere Onboarding-Führung für Erstkonfiguration.
- Importvorschau oder Trockenlauf.
- Erweiterte Logfilter und Suchfunktionen.
- Benachrichtigung bei fehlgeschlagenem Hintergrundsync.
- Feinere per-Datentyp-Syncfenster statt globaler Zeiträume.

## 5. Nicht-Ziele

NightscoutHealthSync soll nicht:

- Therapieentscheidungen treffen oder Dosierungen empfehlen.
- Nightscout-Daten schreiben, ändern oder löschen.
- Eine eigene Cloud, Nutzerkonten oder Telemetrie einführen.
- Apple Health als vollständiges Diabetes-Dashboard ersetzen.
- Mehrere Nightscout-Profile parallel verwalten, solange kein expliziter Bedarf dafür definiert ist.
- Manuell in Apple Health eingetragene ähnliche Werte überschreiben.

## 6. Plattform und technische Rahmenbedingungen

- Zielplattform: iOS 18.0 oder neuer.
- App-Technologie: SwiftUI.
- Persistenz: SwiftData.
- Gesundheitsdaten: HealthKit.
- Hintergrundverarbeitung: BackgroundTasks mit App Refresh und Processing.
- Kurzbefehle: App Intents.
- Build-Konfiguration: XcodeGen über `project.yml`.
- App-Name im Bundle: `Nightscout Sync`.
- Bundle Identifier: `com.local.NightscoutHealthSync`.
- HealthKit-Entitlement ist aktiviert.
- HealthKit Background Delivery Entitlement ist in der Entitlements-Datei vorhanden.
- Hintergrundmodi: `fetch` und `processing`.

## 7. UX- und Inhaltsprinzipien

Die App soll sich wie ein sachliches Gesundheitswerkzeug anfühlen: klar, direkt, lokal, kontrollierbar.

- UI-Sprache ist überwiegend Deutsch.
- Texte erklären Zustände knapp: "Verbunden", "Nicht verbunden", "Sync verschoben", "Zugangsdaten gelöscht".
- Fehler sollen verständlich sein und keine internen Details ohne Nutzen zeigen.
- Statusanzeigen sollen nicht dramatisieren, aber bei Fehlern deutlich sein.
- Nutzerinnen und Nutzer sollen immer sehen können, was zuletzt passiert ist.
- Sensible technische Details dürfen geloggt werden, müssen aber redigiert werden, wenn sie Secrets enthalten könnten.

## 8. Hauptnavigation

Die App besteht aus vier Tabs.

### Status

Ziel: Überblick über Verbindung, Einheit, letzten Sync, aggregierte Importzahlen und aktuelle Vorgänge.

Anzeigen:

- Verbindungsstatus anhand vorhandener Nightscout-URL.
- Erkannte Glukoseeinheit.
- Zeitpunkt des letzten Syncs.
- Aggregierte Importzahlen für Glukose, Kohlenhydrate, Bolus und Basal.
- Anzahl übersprungener Duplikate.
- Anzahl korrigierter Einträge.
- Aktivierte Datentypen.
- Die letzten fünf Logs.

### Sync

Ziel: Daten manuell oder als Backfill importieren und Automatisierung steuern.

Funktionen:

- Datentypen ein- und ausschalten.
- Backfill-Zeitraum wählen.
- Manuelle Synchronisierung starten.
- Automatische Aktualisierung aktivieren oder deaktivieren.
- Hinweis auf verfügbaren Kurzbefehl.
- Ergebnis nach Lauf anzeigen.

### Server

Ziel: Nightscout und Apple Health konfigurieren.

Funktionen:

- Nightscout-URL eintragen.
- Authentifizierungsmethode wählen.
- API Secret oder Access Token speichern.
- HTTP-Testmodus aktivieren.
- HealthKit-Berechtigungen anfordern.
- iOS-App-Einstellungen öffnen.
- Verbindung testen und Glukoseeinheit erkennen.
- Zugangsdaten löschen.


### Logs

Ziel: Sync-Historie nachvollziehen, exportieren und löschen.

Funktionen:

- Letzte Statistiken anzeigen.
- Logs chronologisch anzeigen.
- CSV-Export über Share Sheet.
- Logs und Statistiken lokal löschen.

## 9. User Flows

### 9.1 Erstkonfiguration

1. Nutzerin öffnet die App.
2. Sie wechselt zum Tab "Server".
3. Sie trägt die Nightscout-URL ein.
4. Sie wählt "API Secret" oder "Access Token".
5. Sie gibt die Zugangsdaten ein.
6. Sie tippt "Speichern und prüfen".
7. Die App speichert Zugangsdaten in der Keychain.
8. Die App ruft den Nightscout-Status ab.
9. Die App erkennt die Nightscout-Glukoseeinheit.
10. Die App zeigt "Verbunden, Einheit: ..." oder einen verständlichen Fehler.
11. Nutzerin fordert Apple-Health-Berechtigungen an.

Akzeptanzkriterien:

- Leere URL wird als fehlende Nightscout-URL gemeldet.
- Fehlende Zugangsdaten werden als fehlende Zugangsdaten gemeldet.
- Eine URL ohne Schema wird als HTTPS-URL interpretiert.
- HTTP wird nur akzeptiert, wenn der HTTP-Testmodus aktiv ist.
- API Secrets werden nicht im Klartext in HTTP-Headern gesendet, sondern als SHA1-Hash gemäß Nightscout-Konvention.
- Access Token werden als `token`-Query-Parameter genutzt.

### 9.2 Manueller Sync

1. Nutzerin wechselt zum Tab "Sync".
2. Sie wählt die zu synchronisierenden Datentypen.
3. Sie wählt einen Zeitraum.
4. Sie startet den Sync.
5. Die App validiert Einstellungen und HealthKit-Verfügbarkeit.
6. Die App fordert bei Bedarf HealthKit-Berechtigungen an.
7. Die App lädt Nightscout-Daten.
8. Die App mappt Daten auf HealthKit-Kandidaten.
9. Die App importiert neue Kandidaten, korrigiert eigene geänderte Einträge und überspringt Duplikate.
10. Die App speichert Statistik und Logs.
11. Die App zeigt Import-, Duplikat- und Fehlerzahlen.

Akzeptanzkriterien:

- Der Button ist während des Syncs deaktiviert.
- Ein Lauf ohne Datentypen schlägt verständlich fehl.
- Ein erfolgreicher Lauf erzeugt eine Statistik.
- Wiederholte Läufe mit denselben Daten erzeugen keine doppelten HealthKit-Einträge.

### 9.3 Backfill

Nutzerinnen und Nutzer können historische Daten importieren.

Unterstützte Presets:

- Bis zum Zeitstempel der letzten synchronisierten Daten bis zum aktuellen Zeitpunkt.
- 24 Stunden.
- 48 Stunden.
- 7 Tage.
- 30 Tage.
- 90 Tage.
- 1 Jahr.
- Benutzerdefinierter Zeitraum.
- Alles seit Unix-Epoch.

Anforderungen:

- Benutzerdefinierte Start- und Endzeit dürfen in beliebiger Reihenfolge gewählt werden; die App normalisiert den Zeitraum.
- Große Zeiträume werden intern in 14-Tage-Chunks verarbeitet.
- Nightscout-Abfragen sollen pro Chunk erfolgen, damit große Backfills robuster sind.
- UI und Logs müssen den gewählten Zeitraum nachvollziehbar machen.

### 9.4 Automatische Aktualisierung

Automatische Aktualisierung nutzt iOS BackgroundTasks. iOS entscheidet den genauen Ausführungszeitpunkt.

Verhalten:

- Wenn "Automatisch aktualisieren" aktiv ist, plant die App App Refresh und Background Processing.
- App Refresh soll frühestens nach ca. 30 Minuten erneut laufen.
- Background Processing soll frühestens nach ca. 6 Stunden erneut laufen.
- Hintergrundläufe verwenden den gespeicherten Sync-Fortschritt pro Datentyp; nur beim ersten Lauf ohne Fortschrittsmarke wird ein begrenztes Initialfenster, z. B. 12 Stunden, verwendet.
- Wenn automatische Aktualisierung deaktiviert ist, werden geplante Tasks storniert.
- Shortcut- und manuelle Trigger dürfen auch laufen, wenn automatische Aktualisierung deaktiviert ist.

Akzeptanzkriterien:

- Nach App-Start werden Hintergrundtasks gemäß Einstellung geplant.
- Nach einem Hintergrundlauf wird der nächste passende Task geplant.
- Wenn HealthKit-Daten geschützt sind, wird der Lauf als verschoben oder teilweise abgeschlossen protokolliert.

### 9.5 Automatisches Schließen von Sync-Lücken

Ziel ist, dass die App nicht nur ein festes rollierendes Fenster synchronisiert, sondern regelmäßig die Lücke zwischen dem zuletzt erfolgreich importierten Nightscout-Zeitpunkt und den aktuellen Nightscout-Daten schließt.

Verhalten:

- Die App speichert pro Datentyp den letzten erfolgreich vollständig verarbeiteten Nightscout-Zeitpunkt.
- Automatische Läufe bestimmen für jeden aktivierten Datentyp ein Sync-Fenster aus letzter erfolgreicher Verarbeitung bis jetzt.
- Zusätzlich wird ein Sicherheitsüberlapp von mindestens 30 Minuten vor dem gespeicherten Zeitpunkt abgefragt, damit verspätete oder nachträglich geänderte Nightscout-Daten erfasst werden.
- Wenn kein letzter erfolgreicher Zeitpunkt vorhanden ist, verwendet die App ein begrenztes Initialfenster, z. B. 12 Stunden, und protokolliert den Zustand.
- Große Lücken werden wie Backfills in 14-Tage-Chunks verarbeitet.
- Ein erfolgreicher Chunk aktualisiert den gespeicherten Fortschritt erst nach abgeschlossenem Import und gespeicherter Statistik.
- Bei `partial`, `failed` oder `deferred` bleibt der Fortschritt für nicht vollständig verarbeitete Bereiche unverändert, damit der nächste automatische Lauf dort fortsetzen kann.
- Manuelle Backfills dürfen den gespeicherten Fortschritt erweitern, wenn sie einen Zeitraum vollständig und erfolgreich bis zu einem neueren Zeitpunkt verarbeitet haben.

Akzeptanzkriterien:

- Nach einem erfolgreichen automatischen Lauf ist der gespeicherte Fortschritt pro Datentyp aktualisiert.
- Wenn ein automatischer Lauf wegen geschützter HealthKit-Daten verschoben wird, geht kein Fortschritt verloren.
- Wenn die App mehrere Stunden oder Tage nicht ausgeführt wurde, wird beim nächsten automatischen oder manuellen Lauf die entstandene Lücke geschlossen.
- Wiederholte automatische Läufe mit Überlapp erzeugen keine Duplikate.
- Logs zeigen nachvollziehbar, welches Lückenfenster und welche Chunks verarbeitet wurden.

### 9.6 Kurzbefehle

Die App stellt einen App Intent bereit: "Nightscout synchronisieren".

Verhalten:

- Der Kurzbefehl öffnet die App nicht automatisch.
- Der Lauf verwendet die gleichen Einstellungen wie Hintergrund- und manuelle Syncs.
- Das Dialogergebnis enthält importierte Einträge und übersprungene Duplikate.

Akzeptanzkriterien:

- Der Kurzbefehl ist in iOS Kurzbefehle auffindbar.
- Der Kurzbefehl funktioniert nach abgeschlossener Erstkonfiguration ohne UI-Interaktion.

### 9.7 Log-Export

Nutzerinnen und Nutzer können Logs und Statistiken als CSV exportieren.

Anforderungen:

- Export enthält Statistikzeilen und Logzeilen.
- CSV-Werte sind korrekt gequotet.
- Der Dateiname lautet `nightscout-sync-logs.csv`.
- Export darf keine unredigierten Tokens oder API Secrets enthalten.

## 10. Datentypen und Mapping

### 10.1 Glukose

Nightscout-Quelle:

- Endpoint: `entries/sgv.json`.
- Relevante Felder: `_id`, `sgv`, `date`, `dateString`, `direction`, `device`.

Importbedingungen:

- `sgv` muss vorhanden und größer als 0 sein.
- Es muss ein gültiges Datum aus `date` oder `dateString` vorhanden sein.

HealthKit-Ziel:

- `HKQuantityTypeIdentifier.bloodGlucose`.
- Einheit: mg/dL oder mmol/L.

Einheitenlogik:

- Nightscout-Status liefert die bevorzugte Einheit.
- Wenn Nightscout mmol/L meldet und Werte unter 25 liegen, wird mmol/L verwendet.
- Sonst wird mg/dL verwendet.

Metadaten:

- `HKMetadataKeyExternalUUID`.
- `NightscoutDataType`.
- `NightscoutPayloadHash`.
- `NightscoutImportedAt`.
- `NightscoutSourceSummary`.

### 10.2 Kohlenhydrate

Nightscout-Quelle:

- Endpoint: `treatments.json`.
- Relevante Felder: `_id`, `eventType`, `created_at`, `carbs`.

Importbedingungen:

- Datentyp ist ausgewählt.
- `carbs` muss vorhanden und größer als 0 sein.
- `created_at` muss vorhanden sein.

HealthKit-Ziel:

- `HKQuantityTypeIdentifier.dietaryCarbohydrates`.
- Einheit: Gramm.

### 10.3 Bolusinsulin

Nightscout-Quelle:

- Endpoint: `treatments.json`.
- Relevante Felder: `_id`, `eventType`, `created_at`, `insulin`.

Importbedingungen:

- Datentyp ist ausgewählt.
- `insulin` muss vorhanden und größer als 0 sein.
- Treatment darf kein Basal-Event sein.
- `created_at` muss vorhanden sein.

HealthKit-Ziel:

- `HKQuantityTypeIdentifier.insulinDelivery`.
- Einheit: Internationale Einheiten.
- Metadata Reason: Bolus.

### 10.4 Basalinsulin

Nightscout-Quelle:

- Endpoint: `treatments.json`.
- Relevante Felder: `_id`, `eventType`, `created_at`, `insulin`, `duration`, `absolute`, `rate`.

Importbedingungen:

- Datentyp ist ausgewählt.
- `eventType` muss als Basal-Event erkannt werden.
- `created_at` muss vorhanden sein.
- Entweder:
  - `insulin` ist vorhanden und größer als 0, oder
  - `duration` ist größer als 0 und `absolute` oder `rate` ist größer als 0.

Berechnung:

- Wenn `insulin` vorhanden ist, wird dieser Wert als abgegebene Menge importiert.
- Sonst gilt: `deliveredUnits = unitsPerHour * durationMinutes / 60`.
- Startdatum ist `created_at`.
- Enddatum ist Start plus Dauer. Bei fehlender oder 0-minütiger Dauer entspricht Ende dem Start.

HealthKit-Ziel:

- `HKQuantityTypeIdentifier.insulinDelivery`.
- Einheit: Internationale Einheiten.
- Metadata Reason: Basal.

## 11. Nightscout-Verbindung

### URL-Normalisierung

Die App normalisiert die Nightscout-URL vor API-Aufrufen.

Regeln:

- Leerzeichen am Anfang und Ende werden entfernt.
- Wenn kein Schema vorhanden ist, wird `https://` ergänzt.
- Nur HTTPS ist standardmäßig erlaubt.
- HTTP ist nur im lokalen Testmodus erlaubt.
- Query und Fragment werden entfernt.
- Der Pfad wird so normalisiert, dass er auf `/api/v1` endet.
- Abschließende Slashes werden entfernt.

### Authentifizierung

Unterstützte Methoden:

- API Secret.
- Access Token.

API Secret:

- Das Secret wird lokal in der Keychain gespeichert.
- Für Requests wird der SHA1-Hash als `api-secret`-Header gesendet.

Access Token:

- Das Token wird lokal in der Keychain gespeichert.
- Für Requests wird `token=<value>` als Query-Parameter angehängt.

### Endpoints

Die App nutzt:

- `status.json`, mit Fallback auf `status`.
- `entries/sgv.json`.
- `treatments.json`.

Abfrageparameter:

- Einträge werden über Nightscout `date` in Millisekunden gefiltert.
- Treatments werden über `created_at` als ISO8601 gefiltert.
- `count=100000` wird gesetzt, um große Chunks in einem Request zu ermöglichen.

## 12. HealthKit-Importlogik

### Berechtigungen

Die App fordert Lese- und Schreibzugriff auf die ausgewählten HealthKit-Typen an. Der Lesezugriff ist erforderlich, um Duplikate vor dem Import zu erkennen.

HealthKit-Typen:

- Blutglukose.
- Kohlenhydrate.
- Insulinabgabe.

Wenn HealthKit nicht verfügbar ist, muss die App einen verständlichen Fehler anzeigen und den Sync als fehlgeschlagen protokollieren.

### Geschützte Gesundheitsdaten

HealthKit-Daten können bei gesperrtem Gerät oder vor dem ersten Entsperren nicht verfügbar sein.

Verhalten:

- Die App soll so konfiguriert werden, dass automatisierte Läufe nach dem ersten Entsperren des Geräts möglichst ohne weitere Nutzerinteraktion fortsetzen können.
- Lokale Fortschrittsdaten, Logs, Statistiken und Importrecords dürfen zugunsten robuster Automatisierung mit einer Schutzklasse gespeichert werden, die nach dem ersten Entsperren verfügbar ist.
- HealthKit selbst bleibt maßgeblich durch iOS geschützt; wenn geschützte Gesundheitsdaten vor dem Import nicht verfügbar sind, wird der Sync als `deferred` beendet.
- Wenn geschützte Gesundheitsdaten während des Imports unzugänglich werden, wird der Sync als `partial` oder `deferred` beendet.
- Bereits importierte Daten bleiben erhalten.
- Der nächste automatische Lauf setzt anhand des gespeicherten Fortschritts und Sicherheitsüberlapps fort.

### Duplikaterkennung

Die Importlogik ist idempotent.

Kandidatenebene:

- Jeder Kandidat besitzt einen `externalKey` aus Datentyp und externer ID.
- Kandidaten mit gleichem `externalKey` werden innerhalb eines Laufs dedupliziert.

HealthKit-Ebene:

- Vor dem Speichern sucht die App passende HealthKit-Samples in einem Zeitfenster um den Kandidaten.
- Für Glukose gilt ein Duplikatfenster von 150 Sekunden.
- Für Kohlenhydrate, Bolus und Basal gilt ein Duplikatfenster von 300 Sekunden.
- Exakte Duplikate werden über `HKMetadataKeyExternalUUID` erkannt.
- Payload-Hashes erkennen unveränderte selbst importierte Samples.
- Heuristische Duplikate werden über Zeitfenster, Mengen-Toleranz und Insulin-Reason erkannt.

Toleranzen:

- Glukose: 0.2.
- Kohlenhydrate: 0.1 g.
- Insulin: 0.01 Einheiten.

### Korrekturverhalten

Wenn ein vorhandenes HealthKit-Sample dieselbe externe ID besitzt, aber nicht mehr zum aktuellen Payload passt:

- Wenn das Sample von dieser App stammt, darf es gelöscht und neu gespeichert werden.
- Das Ergebnis wird als korrigierter Eintrag gezählt.
- Wenn das Sample nicht von dieser App stammt, wird es nicht überschrieben und als Duplikat übersprungen.

## 13. Persistenzmodell

Die App speichert lokale Betriebsdaten über SwiftData.

### SyncLogEntry

Zweck: Lokale Ereignisprotokolle.

Felder:

- `id`.
- `createdAt`.
- `levelRaw`: Info, Warnung, Fehler.
- `category`.
- `message`.
- `details`.

Anforderungen:

- Details müssen vor dem Speichern redigiert werden.
- Logs dienen Debugging und Nutzertransparenz.

### SyncStatistic

Zweck: Zusammenfassung einzelner Sync-Läufe.

Felder:

- `id`.
- `startedAt`.
- `endedAt`.
- `triggerRaw`.
- `statusRaw`.
- Importzähler für Glukose, Kohlenhydrate, Bolus und Basal.
- `skippedDuplicates`.
- `correctedEntries`.
- `failedEntries`.

Anforderungen:

- Jeder beendete Sync-Lauf soll eine Statistik erzeugen.
- Statistiken werden für Dashboard und CSV-Export verwendet.

### ImportedSampleRecord

Zweck: Lokaler Importnachweis pro externer Nightscout-Quelle.

Felder:

- `externalKey` als eindeutiger Schlüssel.
- `externalID`.
- `dataTypeRaw`.
- `healthKitUUIDString`.
- `startDate`.
- `endDate`.
- `quantity`.
- `payloadHash`.
- `createdAt`.
- `updatedAt`.

Anforderungen:

- Neue oder korrigierte Importe müssen diesen Datensatz anlegen oder aktualisieren.
- `externalKey` ist zentral für idempotentes Verhalten und spätere Korrekturen.

### SyncProgressRecord

Zweck: Fortschrittsmarke pro Datentyp für automatisches Schließen von Sync-Lücken.

Felder:

- `dataTypeRaw` als eindeutiger Schlüssel.
- `lastFullyProcessedNightscoutDate`.
- `lastAttemptedFromDate`.
- `lastAttemptedToDate`.
- `lastSuccessfulRunAt`.
- `updatedAt`.

Anforderungen:

- Fortschritt wird pro Datentyp gespeichert, nicht nur global pro Sync-Lauf.
- Fortschritt wird erst aktualisiert, wenn der betreffende Zeitraum vollständig verarbeitet wurde.
- Bei fehlgeschlagenen, verschobenen oder nur teilweise abgeschlossenen Läufen bleibt die letzte vollständig verarbeitete Marke erhalten.
- Die Persistenz muss für Hintergrundläufe nach dem ersten Geräteentsperren verfügbar sein.

## 14. Einstellungen und Secrets

### UserDefaults

Nicht-sensitive Einstellungen:

- Nightscout-Basis-URL.
- Authentifizierungsmethode.
- Ausgewählte Datentypen.
- Automatische Aktualisierung.
- HTTP-Testmodus.
- Erkannte Glukoseeinheit.

### Keychain

Sensitive Werte:

- API Secret.
- Access Token.

Anforderungen:

- Secrets werden pro Authentifizierungsmethode gespeichert.
- Secrets werden mit `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` abgelegt, damit Hintergrundsync nach erstem Entsperren möglich ist.
- Beim Löschen sensibler Daten werden alle gespeicherten Authentifizierungswerte entfernt.
- Secrets dürfen nie in Klartext in Logs oder Exporte gelangen.

### Datenschutz zugunsten automatisierter Synchronisierung

Um regelmäßige automatische Synchronisierung und Lückenschluss zu ermöglichen, dürfen lokale nicht-sensitive Betriebsdaten so gespeichert werden, dass sie nach dem ersten Entsperren des Geräts für BackgroundTasks verfügbar sind.

Dazu gehören:

- Sync-Fortschritt pro Datentyp.
- Logs und Statistiken.
- Importrecords ohne Roh-Secrets.
- Nicht-sensitive Einstellungen.

Nicht gelockert werden:

- Speicherung von API Secrets und Access Tokens ausschließlich in der Keychain.
- Redaction von Secrets in Logs und Exporten.
- Keine Analytics, kein Tracking und keine eigene Cloud.
- HealthKit-Berechtigungen und HealthKit-Schutzmechanismen bleiben unverändert durch iOS kontrolliert.

## 15. Sync-Statusmodell

Ein Sync-Lauf endet mit einem Status.

### success

Der Sync wurde abgeschlossen. Es können neue Importe, korrigierte Einträge und übersprungene Duplikate enthalten sein.

### partial

Der Sync hat teilweise Daten verarbeitet, aber nicht vollständig abgeschlossen. Typische Ursachen:

- Einzelne Kandidaten konnten nicht importiert werden.
- HealthKit-Daten wurden während des Imports unzugänglich.

### failed

Der Sync konnte nicht sinnvoll abgeschlossen werden und hat keine erfolgreiche Teilmenge, oder ein Setup-/Netzwerk-/Autorisierungsfehler hat den Lauf verhindert.

### deferred

Der Sync wurde verschoben, weil geschützte Gesundheitsdaten nicht verfügbar waren. Das ist kein permanenter Fehler.

## 16. Fehlerbehandlung

Fehler sollen lokal verständlich und handlungsorientiert sein.

Beispiele:

- Fehlende Nightscout-URL: "Nightscout-URL fehlt."
- Unsichere URL: "Nur HTTPS ist erlaubt. HTTP kann nur im lokalen Testmodus aktiviert werden."
- Fehlende Zugangsdaten: "Zugangsdaten fehlen."
- HealthKit nicht verfügbar: "HealthKit ist auf diesem Gerät nicht verfügbar."
- Nightscout HTTP-Fehler: Statuscode und gekürzter Body.

Anforderungen:

- Netzwerk- und API-Fehler beenden den Sync kontrolliert.
- Einzelne Kandidatenfehler erhöhen `failedEntries`, statt den gesamten Lauf sofort zu beenden, sofern Fortsetzen sinnvoll ist.
- Logs müssen Kategorie, Level, Nachricht und optional redigierte Details enthalten.
- UI-Fehlertexte sollen keine Roh-Secrets enthalten.

## 17. Datenschutz und Sicherheit

Das Produkt arbeitet mit sensiblen Gesundheitsdaten. Datenschutz ist ein Kernmerkmal, nicht nur Compliance.

Anforderungen:

- Keine Analytics.
- Kein Tracking.
- Keine eigene Cloud.
- Keine Übertragung an Drittserver außer dem konfigurierten Nightscout-Server und Apple Health auf dem Gerät.
- Zugangsdaten nur in der Keychain.
- Lokale Logs mit Redaction für Secrets.
- HTTPS standardmäßig verpflichtend.
- HTTP nur explizit im lokalen Testmodus.
- Privacy Manifest muss aktuell bleiben, wenn neue APIs oder Datenerhebungen hinzukommen.
- HealthKit Usage Descriptions müssen klar sagen, warum gelesen und geschrieben wird.

Aktuelle HealthKit-Begründung:

- Lesen: Duplikate vor dem Import erkennen.
- Schreiben: Nightscout-Daten in Apple Health importieren.

## 18. CSV-Export

Der Log-Export ist ein lokales Diagnosewerkzeug.

Format:

- Content Type: CSV.
- Datei: `nightscout-sync-logs.csv`.
- Sektionen: Statistik und Logs.
- Spalten: `section`, `date`, `level`, `category`, `message`, `details`.

Anforderungen:

- Alle Werte werden gequotet.
- Doppelte Anführungszeichen werden korrekt escaped.
- Exportierte Details sind redigiert.
- Export ist deaktiviert, wenn keine Logs und keine Statistiken vorhanden sind.

## 19. Hintergrundverhalten

### App Refresh

Zweck: Regelmäßige leichte Aktualisierung.

Anforderungen:

- Identifier: `com.local.NightscoutHealthSync.refresh`.
- Frühester erneuter Start: ca. 30 Minuten.
- Wird nach Ausführung neu geplant.

### Background Processing

Zweck: Robusterer Wartungs-/Sync-Lauf mit Netzwerkanforderung.

Anforderungen:

- Identifier: `com.local.NightscoutHealthSync.processing`.
- Erfordert Netzwerkverbindung.
- Erfordert keine externe Stromversorgung.
- Frühester erneuter Start: ca. 6 Stunden.
- Wird nach Ausführung neu geplant.
- Bei Ablauf durch iOS wird der Task abgebrochen und als nicht erfolgreich abgeschlossen.

### Automatischer Lückenschluss

Hintergrundläufe verwenden bevorzugt den gespeicherten Sync-Fortschritt pro Datentyp statt ausschließlich eines starren rollierenden Fensters.

Anforderungen:

- Für jeden aktivierten Datentyp wird das Fenster aus gespeicherter Fortschrittsmarke minus Sicherheitsüberlapp bis zum aktuellen Zeitpunkt gebildet.
- Der Sicherheitsüberlapp beträgt standardmäßig 30 Minuten.
- Wenn keine Fortschrittsmarke existiert, wird ein begrenztes Initialfenster verwendet.
- Große Lücken werden in 14-Tage-Chunks verarbeitet.
- Fortschritt wird nur für vollständig verarbeitete Chunks aktualisiert.
- Der automatische Lückenschluss darf die bestehende Duplikat- und Korrekturlogik nicht umgehen.

### Einschränkungen

- iOS garantiert keine exakten Zeitpunkte.
- Hintergrundsync kann durch Energiestatus, Netzwerk, Sperrzustand, HealthKit-Schutz und Systempriorisierung verzögert werden.
- Die UI darf keine exakten Hintergrundintervalle versprechen.

## 20. Qualitätsanforderungen

### Zuverlässigkeit

- Syncs müssen wiederholbar und idempotent sein.
- Große Zeiträume müssen in Chunks verarbeitet werden.
- Fehler in einzelnen Kandidaten sollen möglichst nicht den gesamten Lauf zerstören.
- Bei geschützten HealthKit-Daten muss der Sync sauber verschoben oder teilweise beendet werden.

### Performance

- Backfills sollen API-Requests chunkweise ausführen.
- HealthKit-Suchen sollen auf relevante Zeitfenster begrenzt bleiben.
- UI-Listen sollen mit SwiftData-Queries arbeiten und nicht unnötig blockieren.

### Barrierefreiheit

- Systemcontrols, SF Symbols und SwiftUI-Standardkomponenten sollen bevorzugt werden.
- Texte müssen mit Dynamic Type lesbar bleiben.
- Symbolische Buttons in Toolbars müssen über Systemsemantik verständlich bleiben.

### Lokalisierung

- Neue UI-Texte, Logs und lokale Fehler sollen deutsch formuliert werden, solange die umliegende Datei deutsch ist.
- Technische Exportspalten können englisch bleiben, wenn sie maschinenlesbar sind.

### Wartbarkeit

- Nightscout-Parsing bleibt in `NightscoutModels`.
- API-Aufrufe und URL/Auth-Logik bleiben in `NightscoutClient`.
- Mapping bleibt in `NightscoutMapper`.
- HealthKit-Speichern und Duplikaterkennung bleiben in `HealthKitSyncService`.
- Orchestrierung bleibt in `SyncEngine`.
- Hintergrundregistrierung und Scheduling bleiben in `BackgroundSyncScheduler`.
- Secrets bleiben in `KeychainService` und `SettingsStore`.

## 21. Teststrategie

### Unit Tests

Priorisierte Testbereiche:

- Nightscout-Mapping für Glukose, Kohlenhydrate, Bolus und Basal.
- Basalberechnung aus Rate und Dauer.
- Behandlung von fehlenden oder ungültigen Nightscout-Feldern.
- Nightscout URL-Normalisierung.
- Authentifizierungsverhalten für API Secret und Access Token.
- Payload-Hash-Stabilität.
- Backfill-Zeitraum-Presets.
- Redaction von Tokens und API Secrets.
- Flexible JSON-Decodierung von Zahlen und Datumswerten.

### Integrationstests und manuelle Tests

Erforderlich, weil HealthKit und BackgroundTasks stark vom Gerät abhängen:

- HealthKit-Berechtigungsdialog auf Gerät oder gesundem Simulator.
- Import in Apple Health mit echten HealthKit-Typen.
- Wiederholter Sync mit unveränderten Daten.
- Korrektur eines selbst importierten Samples bei geändertem Nightscout-Payload.
- Verhalten bei gesperrtem Gerät oder geschützten HealthKit-Daten.
- Hintergrundtask-Registrierung und -Ausführung.
- Shortcut-Ausführung ohne App-Öffnung.
- CSV-Export über Share Sheet.

### Build- und Projektchecks

- Nach Änderungen an `project.yml`: `xcodegen generate`.
- Schemes prüfen: `xcodebuild -list -project NightscoutHealthSync.xcodeproj`.
- Tests, wenn Simulator verfügbar ist: `xcodebuild test -project NightscoutHealthSync.xcodeproj -scheme NightscoutHealthSync -destination 'platform=iOS Simulator,name=iPhone 16'`.

## 22. Akzeptanzkriterien für Version 0.1

Version 0.1 gilt als produktfähig für technisch versierte Nutzerinnen und Nutzer, wenn:

- Nightscout-Verbindung mit HTTPS und Access Token funktioniert.
- Nightscout-Verbindung mit API Secret funktioniert.
- HealthKit-Berechtigungen für alle unterstützten Typen angefordert werden können.
- Glukosewerte korrekt importiert werden.
- Kohlenhydrate korrekt importiert werden.
- Bolusinsulin korrekt importiert wird.
- Basalinsulin aus direkter Insulinmenge oder Rate/Dauer korrekt importiert wird.
- Ein zweiter identischer Sync keine Duplikate schreibt.
- Ein geänderter selbst importierter Eintrag korrigiert wird.
- Manuelle Backfills für alle Presets laufen.
- Automatische Aktualisierung planbar und deaktivierbar ist.
- Automatische Läufe schließen die Lücke zwischen letzter erfolgreicher Verarbeitung und aktuellen Nightscout-Daten.
- Sync-Fortschritt wird pro Datentyp gespeichert und bei verschobenen oder fehlgeschlagenen Läufen nicht fälschlich vorgezogen.
- Shortcut-Sync ausführbar ist.
- Logs und Statistiken lokal sichtbar sind.
- CSV-Export funktioniert.
- Zugangsdaten löschbar sind.
- Logs keine Roh-Secrets enthalten.
- Geschützte HealthKit-Daten zu `deferred` oder `partial` führen, nicht zu Datenverlust.

## 23. Bekannte Produktgrenzen

- Die App verwaltet aktuell eine Nightscout-Konfiguration.
- Hintergrundzeitpunkte sind nicht garantiert.
- Der Dashboard-Verbindungsstatus basiert primär auf vorhandener URL und letzter erkannter Einheit, nicht auf einer permanenten Live-Verbindung.
- "Alles" als Backfill kann sehr große Nightscout-Instanzen belasten.
- Es gibt keine Importvorschau vor dem Schreiben in HealthKit.
- Es gibt keine eigene Konflikt-UI für ähnliche manuelle Apple-Health-Einträge.
- Es gibt keine explizite Löschsynchronisierung, wenn Daten in Nightscout entfernt wurden.
- Die Behandlung verschiedener Nightscout-Treatment-Varianten hängt von aktuell implementierten Event- und Feldregeln ab.

## 24. Roadmap-Vorschläge

### Nächste sinnvolle Produktverbesserungen

- Geführtes Onboarding für Server, Auth und HealthKit.
- Klarere Statuskarte mit letzter erfolgreicher Verbindung und letzter Fehlermeldung.
- Importvorschau für Backfills.
- Warnung oder Bestätigung bei "Alles"-Backfill.
- Sichtbare per-Datentyp-Anzeige des automatischen Sync-Fortschritts und noch offener Lücken.
- Logfilter nach Level, Kategorie und Zeitraum.
- Optionale lokale Benachrichtigung bei fehlgeschlagenem Hintergrundsync.
- Tests für URL-Normalisierung, Auth, Redaction und Payload Hashing.
- Detaillierte Importstatistik pro Zeitraum.

### Spätere Erweiterungen

- Unterstützung weiterer Nightscout-Treatment-Typen.
- Erweiterte Konflikterkennung mit Nutzerentscheidung.
- Mehrere Nightscout-Profile.
- Lokalisierung über String Catalogs.
- HealthKit-Readback-Ansicht nur für importierte App-Daten.
- Migrationen für zukünftige SwiftData-Schemaänderungen.

## 25. Offene Fragen

- Welche Nightscout-EventTypes sollen exakt als Bolus, Mahlzeit, Korrektur oder Basal gelten?
- Soll Basalinsulin immer als abgegebene Gesamtmenge importiert werden, oder braucht es eine alternative Darstellung für temporäre Raten?
- Soll "Alles" durch eine Sicherheitsabfrage oder ein maximales Standardfenster begrenzt werden?
- Wie soll die App reagieren, wenn Nightscout-Daten nachträglich gelöscht werden?
- Soll es eine sichtbare Unterscheidung zwischen "letzter Sync erfolgreich" und "Server-URL vorhanden" geben?
- Soll der HTTP-Testmodus in Release-Builds sichtbar bleiben?
- Wie lange sollen Logs und Statistiken standardmäßig lokal aufbewahrt werden?
- Soll CSV-Export zusätzlich Importrecords enthalten oder nur Logs und Statistiken?
- Soll die App Nutzerinnen und Nutzer aktiv benachrichtigen, wenn HealthKit-Berechtigungen fehlen?
- Wie groß soll der Sicherheitsüberlapp für automatischen Lückenschluss final sein: 30 Minuten, 60 Minuten oder pro Datentyp unterschiedlich?

## 26. Relevante Projektbereiche

- App-Start und BackgroundTask-Registrierung: `NightscoutHealthSync/App/NightscoutHealthSyncApp.swift`.
- Tab-Navigation und UI: `NightscoutHealthSync/Views`.
- Nightscout API und Auth: `NightscoutHealthSync/Services/NightscoutClient.swift`.
- Nightscout JSON-Modelle: `NightscoutHealthSync/Services/NightscoutModels.swift`.
- Mapping nach HealthKit: `NightscoutHealthSync/Services/NightscoutMapper.swift`.
- HealthKit-Kandidaten und Metadaten: `NightscoutHealthSync/Services/HealthKitImportCandidate.swift`.
- HealthKit Import, Duplikate und Korrektur: `NightscoutHealthSync/Services/HealthKitSyncService.swift`.
- Sync-Orchestrierung: `NightscoutHealthSync/Services/SyncEngine.swift`.
- Hintergrundsync: `NightscoutHealthSync/Services/BackgroundSyncScheduler.swift`.
- Einstellungen und Secrets: `NightscoutHealthSync/Services/SettingsStore.swift`, `NightscoutHealthSync/Services/KeychainService.swift`.
- Redaction und Logs: `NightscoutHealthSync/Services/Redactor.swift`, `NightscoutHealthSync/Services/SyncLogger.swift`.
- SwiftData-Modelle: `NightscoutHealthSync/Models/PersistentModels.swift`.
- Shortcut-Integration: `NightscoutHealthSync/Intents/RunNightscoutSyncIntent.swift`.
- Projektkonfiguration: `project.yml`.
- Mapper-Tests: `NightscoutHealthSyncTests/NightscoutMapperTests.swift`.
