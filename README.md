# Gravity

Persönliche Gym-App für das iPhone (SwiftUI, iOS 26). Planung und Umfang:

- [`docs/design.md`](docs/design.md) – Design und Feature-Entscheidungen
- [`docs/requirements.md`](docs/requirements.md) – Anforderungen mit IDs (z. B. `WO-11`)
- [`docs/architecture.md`](docs/architecture.md) – Module, Datenmodell, Meilensteine

## Projekt öffnen und auf dem iPhone starten

Voraussetzung: **Xcode 26** und ein iPhone mit **iOS 26**.

Ein **kostenloser Apple-Account (Personal Team)** reicht. iCloud-Sync ist standardmäßig aus.

1. `Gravity.xcodeproj` in Xcode öffnen. Xcode lädt das lokale Paket `Packages/GravityKit` automatisch.
2. **Team eintragen (einmalig):** `Config/Local.example.xcconfig` nach `Config/Local.xcconfig` kopieren
   und dort `DEVELOPMENT_TEAM` auf deine Team-ID setzen. Die Datei ist von Git ausgenommen.
   Die ID zeigt dieser Terminal-Befehl hinter `OU=` an:
   `security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject`
   Das Team **nicht** unter *Signing & Capabilities* auswählen: Das ändert `project.pbxproj`, und
   *Integrate › Pull* verlangt danach jedes Mal ein Stash. Hast du es doch getan, die Änderung mit
   *Integrate › Discard All Changes* verwerfen (oder beim Pull ohne „Apply Stash“ stashen).
3. **Bundle-ID:** Standard ist `com.nathanoj31.gravity`. Meldet Xcode, dass sie vergeben ist, in
   `Config/Local.xcconfig` eine eigene setzen.
4. iPhone per Kabel verbinden, oben als Ziel auswählen und **Run** (⌘R) drücken. Beim ersten Mal
   auf dem iPhone *Einstellungen › Datenschutz & Sicherheit › Entwicklermodus* aktivieren und unter
   *Allgemein › VPN & Geräteverwaltung* dem Entwicklerzertifikat vertrauen.

**Grenzen des Personal Teams:** Die installierte App läuft **7 Tage**, danach einfach erneut aus
Xcode starten. Die Daten bleiben dabei erhalten, solange die App nicht gelöscht wird.
Details und Auswirkungen auf spätere Features: `docs/architecture.md`, Abschnitt 1.1.

**iCloud-Sync später einschalten** (bezahlter Apple-Developer-Account nötig): in
`Config/Local.xcconfig` die Zeile `GRAVITY_ICLOUD = YES` setzen. Damit nutzt das Target
`Config/Gravity-iCloud.entitlements` (CloudKit-Container `iCloud.<Bundle-ID>`), und der Code
startet die Datenbank mit Sync. Bestehende lokale Daten werden dabei hochgeladen. Ist der Container
unter *Signing & Capabilities › iCloud* rot markiert, dort aktualisieren bzw. mit „+“ anlegen.

Apple Health folgt mit Meilenstein M4; die HealthKit-Capability wird dann ergänzt.

## Struktur

```
App/                     App-Target: Einstieg, AppContainer (Dependency Injection), AppRouter, Tabs
Config/                  xcconfig (Signing, iCloud-Schalter), Info.plist-Ergänzungen, Entitlements
Packages/GravityKit/     Gesamter übriger Code als Swift-Package mit kleinen Targets
  Sources/Domain/        Reine Werte-Typen (Einheiten, Muskelgruppen, Satztypen …)
  Sources/Persistence/   SwiftData-Schema v1 (CloudKit-tauglich), Migrationsplan, Repositories
  Sources/DesignSystem/  Farben, Typografie, Kacheln, Mini-Charts, Haptik, Eingabe-Bausteine
  Sources/WorkoutSession/ Laufendes Training: Editor, Session-Controller, Pausentimer (WO-11, WO-22)
  Sources/Services/      Systemdienste mit Protokoll, echter Implementierung und Attrappe (Mitteilungen, Backup)
  Sources/Features/      Ein Target je Bereich (Home, Training, Übungen, Workout, Verlauf, Körper, Suche, Einstellungen)
  Tests/                 Swift-Testing-Tests je Modul
```

Die Abhängigkeitsregeln aus `docs/architecture.md` (Abschnitt 2.1) sind in `Package.swift`
festgelegt: Features kennen sich nicht gegenseitig, Domain hängt von nichts ab.

## Tests und Stil

- **Tests:** in Xcode mit ⌘U (Schema *Gravity*, iPhone-Simulator). Die CI führt sie bei jedem PR aus.
- **Stil:** [SwiftLint](https://github.com/realm/SwiftLint) mit `.swiftlint.yml`
  (`brew install swiftlint`, dann `swiftlint` im Repo-Ordner). Die CI prüft streng.
- **Konventionen:** Code und Typen auf Englisch, Oberflächentexte auf Deutsch.
  Gewichte werden immer in kg, Distanzen in m gespeichert.

## Neues erweitern

- **Neues Feature:** Ordner unter `Sources/Features/<Name>` anlegen und den Namen in
  `features` in `Package.swift` ergänzen (mit zusätzlichen Abhängigkeiten, z. B. `WorkoutSession`). Im App-Target das Produkt unter
  *Frameworks, Libraries* hinzufügen und im `RootView` bzw. `AppRouter` einhängen.
- **Neuer Systemdienst:** Ordner unter `Sources/Services/<Name>` mit Protokoll, echter Implementierung
  und Attrappe, Name (mit Abhängigkeiten) in `services` in `Package.swift`. Nur der `AppContainer` erzeugt die echte Implementierung.
- **Übung zur Grundliste hinzufügen:** in `BuiltInExerciseCatalog` eintragen und `version` erhöhen;
  beim nächsten Start werden nur fehlende Übungen angelegt.
- **Datenmodell ändern:** neue `SchemaV2` anlegen (nur hinzufügend), in
  `GravityMigrationPlan` eintragen und `CurrentSchema` umstellen. Details im Kommentar dort.
