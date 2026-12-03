# Gravity

Persönliche Gym-App für das iPhone (SwiftUI, iOS 26). Planung und Umfang:

- [`docs/design.md`](docs/design.md) – Design und Feature-Entscheidungen
- [`docs/requirements.md`](docs/requirements.md) – Anforderungen mit IDs (z. B. `WO-11`)
- [`docs/architecture.md`](docs/architecture.md) – Module, Datenmodell, Meilensteine

## Projekt öffnen und auf dem iPhone starten

Voraussetzung: **Xcode 26** und ein iPhone mit **iOS 26**.

1. `Gravity.xcodeproj` in Xcode öffnen. Xcode lädt das lokale Paket `Packages/GravityKit` automatisch.
2. **Team eintragen:** `Config/Local.example.xcconfig` nach `Config/Local.xcconfig` kopieren und
   `DEVELOPMENT_TEAM` setzen (die Team-ID steht in Xcode unter *Settings › Accounts* bzw. auf
   developer.apple.com unter *Membership*). Alternativ im Target *Gravity › Signing & Capabilities*
   das Team auswählen.
3. **Bundle-ID:** Standard ist `com.nathanoj31.gravity`. Ist sie schon vergeben, in
   `Config/Local.xcconfig` eine eigene setzen.
4. **iCloud (CloudKit):** Das Target bringt die iCloud-Capability mit dem Container
   `iCloud.<Bundle-ID>` mit. Beim ersten Build legt Xcode App-ID und Container an. Ist der Container
   unter *Signing & Capabilities › iCloud* rot markiert, dort auf den Aktualisieren-Pfeil klicken
   bzw. den Container mit „+“ anlegen.
   - **Ohne bezahlten Developer-Account** gibt es kein iCloud. Dann in `Config/Local.xcconfig`
     `CODE_SIGN_ENTITLEMENTS = Config/Gravity-NoCloud.entitlements` setzen. Die App läuft mit
     lokaler Datenbank; die Einstellungen zeigen „iCloud-Sync: Nur lokal“.
5. iPhone per Kabel verbinden, oben als Ziel auswählen und **Run** (⌘R) drücken. Beim ersten Mal
   auf dem iPhone *Einstellungen › Datenschutz & Sicherheit › Entwicklermodus* aktivieren und ggf.
   unter *Allgemein › VPN & Geräteverwaltung* dem Entwicklerzertifikat vertrauen.

Apple Health folgt mit Meilenstein M4; die HealthKit-Capability wird dann ergänzt.

## Struktur

```
App/                     App-Target: Einstieg, AppContainer (Dependency Injection), AppRouter, Tabs
Config/                  xcconfig, Info.plist-Ergänzungen, Entitlements
Packages/GravityKit/     Gesamter übriger Code als Swift-Package mit kleinen Targets
  Sources/Domain/        Reine Werte-Typen (Einheiten, Muskelgruppen, Satztypen …)
  Sources/Persistence/   SwiftData-Schema v1 (CloudKit-tauglich), Migrationsplan, Repositories
  Sources/DesignSystem/  Farben, Typografie, Kacheln, Mini-Charts, Haptik
  Sources/Features/      Ein Target je Bereich (Home, Training, Verlauf, Körper, Suche, Einstellungen)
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
  `featureNames` in `Package.swift` ergänzen. Im App-Target das Produkt unter
  *Frameworks, Libraries* hinzufügen und im `RootView` bzw. `AppRouter` einhängen.
- **Datenmodell ändern:** neue `SchemaV2` anlegen (nur hinzufügend), in
  `GravityMigrationPlan` eintragen und `CurrentSchema` umstellen. Details im Kommentar dort.
