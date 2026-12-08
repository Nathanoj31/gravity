# Gravity – Architektur

> Stand: 03.12.2026 · Status: **Entwurf zur Abstimmung** (noch kein App-Code)
>
> Setzt [`requirements.md`](requirements.md) um. Anforderungs-IDs (z. B. `WO-11`) verweisen dorthin.

Jonathans wichtigste Vorgabe: **sauberer, modularer, leicht erweiterbarer Code.** Daraus folgen die Leitlinien:

1. **Kleine Module mit klaren Grenzen.** Jedes Feature ist ein eigenes Swift-Package-Target. Features kennen sich nicht gegenseitig.
2. **Logik ohne UI.** Berechnungen (1RM, Overload, Regeneration, Score …) sind reine Swift-Funktionen ohne SwiftUI, SwiftData oder Systemframeworks und damit vollständig testbar.
3. **Systemdienste hinter Protokollen.** HealthKit, Live Activity, Spotify, Standort, Gym-Website usw. werden über Protokolle angesprochen. Ausfälle bleiben lokal (NF-08), und für Tests und Previews gibt es Attrappen.
4. **Lokal zuerst.** Die lokale Datenbank ist die Wahrheit, iCloud synchronisiert im Hintergrund (NF-01).
5. **Erweitern statt umbauen.** Neue Kacheln, Importer und Übungstypen werden über Registrierungen ergänzt (NF-07).

---

## 1. Technologie

| Bereich | Wahl | Begründung |
|---|---|---|
| Mindestversion | **iOS 26** | Nur Jonathans iPhone; aktuelles Liquid-Glass-Design passt zur schwebenden Pill-Navigation |
| Sprache | **Swift 6** mit strikter Nebenläufigkeitsprüfung | Fehler bei Threads werden schon beim Kompilieren erkannt |
| UI | **SwiftUI**, `@Observable` | Vorgabe |
| Diagramme | **Swift Charts** | Native Mini-Charts und Detail-Charts |
| Datenbank | **SwiftData**, optional mit **CloudKit** (private Datenbank) | Lokal gespeichert; iCloud-Sync ohne eigenes Backend (DA-01), sobald ein bezahlter Developer-Account da ist (siehe 1.1) |
| Einstellungen | `UserDefaults` (später zusätzlich `NSUbiquitousKeyValueStore`) | Kleine Werte; iCloud-Abgleich erst mit bezahltem Account (siehe 1.1) |
| Gesundheit | **HealthKit** | DA-02, DA-03, DA-06 |
| Live Activity | **ActivityKit** + **WidgetKit**-Extension | SY-01, SY-02 |
| Kurzbefehle | **App Intents** | SY-03, Grundlage für spätere Siri-Integration |
| Standort | **Core Location** (`CLMonitor`, Regionsüberwachung) | SY-04, nur Erinnerung, kein Auto-Start |
| Mitteilungen | **UserNotifications** | Pausenende im Hintergrund (WO-11), Check-in |
| Musik | **Spotify iOS SDK** (App Remote) | WO-23 |
| Tests | **Swift Testing** | Unit-Tests für alle Module |
| CI | **GitHub Actions** (macOS-Runner): Build und Tests bei jedem PR | Qualität bei paralleler Arbeit |

Fremdabhängigkeiten nur, wo es nicht anders geht (aktuell nur das Spotify SDK).

### 1.1 Signieren ohne bezahlten Developer-Account

Jonathan signiert mit einem **kostenlosen Personal Team** (Stand 03.12.2026). Laut Apples Tabelle
[Supported capabilities (iOS)](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)
gilt für die Capabilities, die Gravity braucht:

| Capability bzw. Funktion | Personal Team | Betrifft | Folge für Gravity |
|---|---|---|---|
| HealthKit | ✅ | M4, M7 (DA-02/03/06) | Wie geplant umsetzbar |
| App Groups | ✅ | M6 (Live Activity, später Widgets/Watch) | Gemeinsamer Datenbereich App ↔ Extension möglich |
| Background Modes | ✅ | WO-11, SY-04 | Wie geplant |
| Maps / Core Location | ✅ (ohne Routing) | SY-04 | Regionsüberwachung braucht keine Capability |
| Live Activity / Widget-Extension | ✅ (keine eigene Capability) | M6 (SY-01/02) | Lokale Updates aus der App gehen; **Updates per Push nicht**. Passt zur Architektur (Updates nur bei Zustandswechseln aus der App, Countdown über `Text(timerInterval:)`) |
| App Intents / Kurzbefehle | ✅ (keine Capability nötig) | M6 (SY-03) | „Training starten“ und NFC-Automation laufen über die Kurzbefehle-App; Gravity selbst braucht kein NFC |
| Lokale Mitteilungen | ✅ (keine Capability nötig) | WO-11, SY-04 | Wie geplant |
| iCloud: CloudKit | ❌ | DA-01 | **Aus.** Lokale Datenbank; per `GRAVITY_ICLOUD = YES` einschaltbar, sobald ein Account da ist |
| iCloud: Key-Value-Speicher, iCloud Documents | ❌ | Einstellungen, DA-08 | Einstellungen nur lokal; automatisches Backup nicht direkt in iCloud Drive, sondern Export über den Dateien-Dialog (dort kann iCloud Drive als Ziel gewählt werden) |
| Push Notifications | ❌ | CloudKit-Sync, Live-Activity-Push | Nicht nötig, solange iCloud aus ist |
| Siri, Time Sensitive Notifications, NFC Tag Reading | ❌ | später | Siri-Sprachbefehle (P2) brauchen einen Account; Pausenende-Mitteilungen sind normale Mitteilungen |

Weitere Grenzen des Personal Teams: Das Provisioning-Profil läuft nach **7 Tagen** ab (App aus
Xcode neu installieren, Daten bleiben erhalten), höchstens **3 eigene Apps** gleichzeitig auf dem
Gerät und **10 neue App-IDs pro 7 Tage**. Die Live-Activity-Extension (M6) bekommt eine eigene App-ID
und zählt mit. Weil die Datenbank ohne iCloud nur auf dem iPhone liegt, wird das JSON-Backup (DA-08)
wichtiger; es sollte früh nach M1 kommen.

**Umschalten auf iCloud:** `Config/Base.xcconfig` wählt über `GRAVITY_ICLOUD` die Entitlements
(`Gravity.entitlements` leer, `Gravity-iCloud.entitlements` mit CloudKit) und setzt die
Compile-Bedingung `ICLOUD_SYNC`, die der `AppContainer` an `GravityModelContainer.makeForApp(cloudSync:)`
weitergibt. Das Schema hält die CloudKit-Regeln (3.1) schon heute ein, damit der spätere Wechsel ohne
Migration klappt.

---

## 2. Projektstruktur

Ein schlankes Xcode-Projekt plus ein lokales Swift Package `GravityKit` mit vielen kleinen Targets.

```
gravity/
├── Gravity.xcodeproj
├── App/                          # App-Target: nur Einstieg, Zusammenstecken, Navigation
│   ├── GravityApp.swift
│   ├── AppContainer.swift        # erzeugt Services und Repositories (Dependency Injection)
│   └── AppRouter.swift           # Tabs, Routen, Deep Links
├── Extensions/
│   └── GravityLiveActivity/      # WidgetKit-Extension für Live Activity + Dynamic Island
├── Packages/GravityKit/
│   ├── Package.swift
│   └── Sources/
│       ├── Domain/               # reine Typen: Einheiten, Muskelgruppen, Satztypen, Werte-Objekte
│       ├── Engines/              # reine Logik, eine Datei-Gruppe je Rechner
│       │   ├── StrengthEngine/   # 1RM, Bestleistungen, Volumen, Bodyweight-Volumen
│       │   ├── ProgressionEngine/# Overload, Deload, Aufwärmen, Kalibrierung, Plattenrechner, Geräte-Umrechnung
│       │   ├── RecoveryEngine/   # Muskelregeneration und Heatmap-Werte
│       │   └── InsightsEngine/   # Session-Score, Streaks, Wochenrückblick, Vergleich, Wrapped
│       ├── Persistence/          # SwiftData-Modelle, Schema-Versionen, Repositories
│       ├── DesignSystem/         # Farben, Typografie, Kacheln, Pill-Navigation, Chart-Bausteine, Haptik
│       ├── Services/             # Protokolle + Implementierungen, je ein Target:
│       │   ├── HealthService/
│       │   ├── LiveActivityService/
│       │   ├── NotificationService/
│       │   ├── LocationService/
│       │   ├── MusicService/     # Spotify
│       │   ├── GymOccupancyService/
│       │   └── DataTransfer/     # Importer (V1: Apple Health; später Hevy) und Export/Backup
│       ├── WorkoutSession/       # Zustand des laufenden Trainings (geteilt von Feature + Live Activity)
│       └── Features/
│           ├── HomeFeature/
│           ├── WorkoutFeature/   # Live-Workout-Ansicht
│           ├── PlansFeature/     # Pläne, Splits, Mesozyklen, Vorlagen
│           ├── ExercisesFeature/ # Übungen, Suche, Favoriten, Varianten, Detailseite
│           ├── HistoryFeature/   # Verlauf, Kalender-Heatmap, Auswertungen, Vergleich, Wrapped
│           ├── BodyFeature/      # Gewicht, Maße, Regeneration, Heatmap, Schmerznotizen
│           ├── SearchFeature/
│           └── SettingsFeature/  # Einstellungen, Onboarding, Import/Export-Oberfläche
└── docs/
```

### 2.1 Abhängigkeitsregeln

```
App ──► Features ──► WorkoutSession ──► Persistence ──► Domain
           │                │                              ▲
           ├──► Engines ────┴──────────────────────────────┤
           ├──► DesignSystem ──────────────────────────────┤
           └──► Service-Protokolle ────────────────────────┘
```

- **Domain** hängt von nichts ab.
- **Engines** hängen nur von Domain ab (kein SwiftUI, kein SwiftData).
- **Features** hängen nie von anderen Features ab. Navigation zwischen Features läuft über Routen im `AppRouter`.
- **Features** kennen nur **Protokolle** von Services, nie die Implementierung. Die konkreten Services steckt der `AppContainer` zusammen und gibt sie über die SwiftUI-Environment weiter.
- Diese Regeln sind durch die Targets in `Package.swift` erzwungen: Ein Verstoß kompiliert nicht.

### 2.2 Schichten innerhalb eines Features

| Schicht | Aufgabe |
|---|---|
| **View** (SwiftUI) | Nur Darstellung, keine Logik |
| **Model** (`@Observable`) | Bildschirmzustand, reagiert auf Eingaben, ruft Repositories, Engines und Services |
| **Repository** (in Persistence) | Lesen und Schreiben der Daten; Features greifen nicht direkt auf SwiftData-Abfragen zu, außer über bereitgestellte Query-Helfer für Listen |
| **Engine** | Rechnet mit einfachen Werte-Typen aus Domain |

---

## 3. Datenmodell

SwiftData-Modelle in `Persistence`, synchronisiert über CloudKit. Engines rechnen nicht mit diesen Modellen, sondern mit schlanken Werte-Typen aus `Domain`. Die Repositories übersetzen zwischen beiden.

```
Exercise ─┬─< ExerciseVariant (Gerät/Maschine, Schritte, Umrechnung)
          ├─< MuscleTarget (Muskel, primär/sekundär)
          ├─< ExerciseNote
          └─< Alternatives (Ersatzübungen)

Plan ─< PlanDay ─< PlanExercise ─< PlannedSet
Mesocycle ─< MesocycleWeek ──► Plan
Template (aus Verlauf) ─< PlanExercise

Workout (Session) ─< WorkoutExercise ─< SetEntry
   │                    │                 ├─ side: beide/links/rechts
   │                    │                 ├─ participant: ich/Partner
   │                    └─► ExerciseVariant
   └─ Spindnummer, Start/Ende, Quelle (live/nachgetragen/import), Health-ID

BodyMeasurement (Typ, Wert, Datum)   # Körpergewicht, KFA, Umfänge
PainNote (Muskel/Körperstelle, Stärke, aktiv)
PlateInventory / BarProfile          # verfügbare Scheiben und Stangen
ImportRecord                          # verhindert doppelte Importe (DA-07)
```

Wichtige Felder:

| Modell | Felder (Auszug) |
|---|---|
| `Exercise` | `id`, `name`, `kind` (Gewicht/Bodyweight/Bodyweight+Zusatz/Zeit/Cardio), `isUnilateral`, `isFavorite`, `defaultRestSeconds`, `repRange`, `targetRIR`, `isArchived` |
| `ExerciseVariant` | `id`, `name` (z. B. „Butterfly Marke A“), `equipment` (Langhantel/Kurzhantel/Kabel/Maschine/plate-loaded), `weightStep`, `barWeight`, `conversionFactor`, `conversionOffset` |
| `SetEntry` | `id`, `order`, `type` (Arbeit/Aufwärmen/Drop/Versagen), `weight`, `reps`, `rir`, `side`, `participant`, `bodyweightSnapshot`, `addedWeight`, `assistWeight`, `durationSeconds`, `distanceMeters`, `incline`, `watts`, `level`, `completedAt` |
| `WorkoutExercise` | `order`, `supersetGroup`, `variant`, `skippedBecauseBusy` |

### 3.1 Regeln für CloudKit-Sync

CloudKit stellt Bedingungen an SwiftData-Modelle. Sie gelten von Anfang an:

- Jedes Attribut ist optional oder hat einen Standardwert.
- Alle Beziehungen sind optional.
- Keine `@Attribute(.unique)`-Felder; Eindeutigkeit über eine eigene `id: UUID` und Prüfung in den Repositories.
- Gewichte werden immer in **Kilogramm** gespeichert, Distanzen in **Metern**. Umrechnung in lbs/mi nur in der Anzeige (SE-01).
- Schema-Änderungen nach dem ersten Produktiv-Sync nur **hinzufügend**. Dafür gibt es ab Tag 1 `VersionedSchema` und einen `SchemaMigrationPlan` (NF-09).

---

## 4. Laufendes Training

`WorkoutSession` ist das Herzstück für WO-*, SY-01/02 und NF-02.

- Ein `WorkoutSessionController` (`@MainActor`, `@Observable`) hält den Zustand des laufenden Trainings.
- **Jede Änderung wird sofort gespeichert** (das `Workout` existiert ab Start in der Datenbank). Nach App-Absturz oder Neustart wird die offene Session beim Start wieder aufgenommen (WO-22).
- **Pausentimer** speichern das **Endzeitpunkt-Datum**, nicht einen tickenden Zähler. Dadurch läuft der Timer im Hintergrund korrekt weiter (WO-11):
  - Beim Pausenstart wird eine lokale Mitteilung für das Ende geplant.
  - Live Activity und Dynamic Island zeigen den Countdown systemseitig (`Text(timerInterval:)`) an, ohne dass die App laufen muss.
- **Live Activity** wird nur bei Zustandswechseln aktualisiert (Satz erledigt, Übung gewechselt). Buttons darin („Satz erledigt“, „Pause überspringen“) sind App Intents, die den Controller ansprechen.
- Smarte Pausen, Aufwärmsätze, Vorschläge und Kalibrierung kommen aus der `ProgressionEngine`. Der Controller fragt sie nur ab.

---

## 5. Systemdienste

Jeder Dienst hat ein Protokoll und mindestens zwei Implementierungen: die echte und eine Attrappe (für Previews, Tests und den Simulator).

| Dienst | Aufgabe | Verhalten bei Ausfall |
|---|---|---|
| `HealthService` | Workouts und Körperwerte lesen/schreiben | Schreibvorgänge landen in einer Warteschlange (Outbox) und werden nachgeholt |
| `LiveActivityService` | Live Activity starten, aktualisieren, beenden | Training läuft normal weiter |
| `NotificationService` | Pausenende, Check-in-Erinnerung | Haptik/Ton in der App bleibt |
| `LocationService` | Regionsüberwachung um das Gym, nur Erinnerung (SY-04) | Erinnerung entfällt |
| `MusicService` | Spotify steuern | Musik-Bereich zeigt „nicht verbunden“ |
| `GymOccupancyService` | Auslastung als JSON von der Gym-Website laden (`/club/api/usage/week/<Club-ID>`), in Domain-Typen übersetzen, mit Zeitstempel zwischenspeichern | Kachel zeigt „nicht verfügbar“ (SY-05) |
| `DataTransfer` | Import/Export | Fehlerbericht mit Zeilen, die nicht zugeordnet werden konnten |

**Stand M1:** `NotificationService` (Pausenende) ist umgesetzt. Die Übungsauswahl braucht das
WorkoutFeature aus dem ExercisesFeature; weil Features sich nicht kennen, reicht der `AppContainer`
sie als `ExercisePickerProvider` herein. Der Pausentimer liegt als kurzlebiger Sitzungszustand in den
`UserDefaults` (`RestTimerStore`), nicht im Datenmodell.

**Backup (DA-08, vorgezogen aus M7-B):** `DataTransfer` enthält `BackupManaging` mit `FileBackupManager`
und `PreviewBackupManager`. Das JSON-Backup hat je Modell eine flache Liste, Beziehungen stehen als UUID darin;
`formatVersion` steigt nur bei inkompatiblen Änderungen, neue Felder kommen als Optional dazu. Wiederherstellen
ersetzt alle Daten in einem einzigen `save()` und legt vorher eine Sicherheitskopie an. Automatische Backups
(wöchentlich, die letzten acht) liegen in `Documents/Backups`, sichtbar in der Dateien-App. Kommt ein neues
Modell ins Schema, braucht es einen Datensatz in `DataTransfer/Backup` und je eine Zeile in Snapshot und Restore.

**Stand M2 (Rechenkern):** Vier Targets unter `Sources/Engines`, jeweils reine Werte-Typen mit Parametern als `struct`:
`StrengthEngine` (`ExerciseSession`, `OneRepMax`, `PersonalRecordFinder`, `MuscleVolumeCalculator`),
`ProgressionEngine` (`OverloadAdvisor`, `PlateCalculator`, `WarmupCalculator`, `Calibration`, `SmartRestPolicy`, `DeloadAdvisor`;
nutzt die StrengthEngine mit), `RecoveryEngine` (`RecoveryModel`) und `InsightsEngine` (`SessionScore`, `StreakCalculator`,
`WeeklyReview`, `Comparison`, `TrainingTimeDistribution`). Die Geräte-Umrechnung (`VariantConversion`) liegt in Domain, weil
Engines und Persistenz sie teilen. Angebunden an Oberfläche und Training werden die Engines in M3 bis M5.

**Stand M3 (Pläne):** `PlanRepository` verwaltet Pläne, Tage, Planübungen, Vorlagen und Mesozyklen. Ein Training startet
aus einem `WorkoutBlueprint` (Plantag, Vorlage oder Wiederholung), den der `WorkoutEditor` übernimmt.
`WorkoutEditor+Coaching` bindet die ProgressionEngine an (Overload-Vorschlag, Aufwärmsätze, Kalibrierung, Platten,
smarte Pause, Ersatzübung). Features importieren sich nicht gegenseitig; Auswahllisten über Feature-Grenzen hinweg
laufen über den generischen `PickerProvider` im DesignSystem.

**Stand M4 (Körper und Health):** `HealthService` kapselt HealthKit hinter `HealthStoring` (echte Implementierung
`HealthKitStore`, Attrappe `PreviewHealthStore`). Der `HealthSyncManager` nutzt die Datenbank als Outbox: Trainings und
Körperwerte ohne `healthKitID` seit dem Einschalten gelten als offen und werden beim nächsten Abgleich geschrieben
(nach Trainingsende, beim Öffnen der App, nach neuen Messwerten). Körpergewicht anderer Apps wird übernommen.
Das BodyFeature zeigt Gewicht mit 7-Tage-Trend (`BodyWeightTrend`), Maße inkl. eigener Maße, Regeneration und
Belastung als Muskelkarte (`RecoveryModel`, `MuscleVolumeCalculator`) und Schmerznotizen (`PainNoteRepository`);
aktive Notizen erscheinen im Training bei Übungen mit dem betroffenen Muskel.

**Stand M5 (Auswertungen):** Das Target `Analytics` übersetzt gespeicherte Trainings einmal in Engine-Eingaben
(`WorkoutAnalytics` mit `WorkoutDigest`s, `ExerciseHistory`, `MuscleStatus`) und wird von Home, Verlauf, Übungen,
Körper und Training genutzt. Das Home-Dashboard besteht aus Typen, die `DashboardTile` implementieren und in
`DashboardTiles.all` registriert sind; Reihenfolge und Sichtbarkeit speichert `DashboardLayout`. Detailseiten:
Wochenrückblick, Kalender-Heatmap mit Streak, Trainingszeit, Volumen pro Muskel mit Balance und Zeitraum-Vergleich.

**Stand M6 (System-Integration):** Vier neue Service-Targets, jeweils mit Protokoll, echter Implementierung und Attrappe.
`GymOccupancyService` lädt die Auslastung (`FitnessFirstOccupancyService`, Actor mit 5-Minuten-Cache) und übersetzt sie mit
einem nachsichtigen `OccupancyParser`; Home zeigt Kachel und Wochenansicht, Fehler nur als „nicht verfügbar“.
`LocationService` plant die Check-in-Erinnerung als `UNLocationNotificationTrigger` (Standortfreigabe „Beim Verwenden“ reicht);
der `AppDelegate` öffnet beim Antippen nur den Start-Dialog. `LiveActivityService` enthält `WorkoutActivityAttributes`,
den `ActivityKitLiveActivityController` und die Intents „Satz erledigt“/„Pause überspringen“ und wird von App und
Widget-Extension (`Extensions/GravityLiveActivity`, Bundle-ID der App plus `.LiveActivity`) gemeinsam genutzt. Den Stand
berechnet der `WorkoutActivityMapper` im App-Target; der `RootView` meldet nur Änderungen. Kurzbefehl `StartWorkoutIntent`
(mit optionalem `PlanDayEntity`) und Mitteilungen landen über `LaunchRequests` beim Router. `MusicService` kapselt die
Musiksteuerung über das Spotify iOS SDK (Swift Package `spotify/ios-sdk`): `SpotifyRemoteController` meldet sich
über `gravity://spotify-login-callback` an, verbindet sich mit der laufenden Spotify-App, trennt im Hintergrund und
verbindet im Vordergrund still neu. Die Client-ID steht in `Config/Base.xcconfig` (`SPOTIFY_CLIENT_ID`); fehlt sie,
öffnet `SpotifyLinkController` nur die Spotify-App.

**Stand M7 (Daten und Einstieg):** `HealthSyncManager.importHistory(since:)` übernimmt Trainings anderer Apps und
Körpergewicht aus Health; die Health-ID verhindert Duplikate, Cardio wird zu einer Cardio-Übung mit einem Satz.
Einheiten (`GravityUnits`: kg/lbs, km/mi) wirken nur in `GravityFormat` und `MetricKind`, gespeichert wird weiter metrisch.
Die Akzentfarbe (`AccentChoice`) kommt über `GravityColor.accent` und `.gravityTheme`. `TrainingSettings` (Pausen, Stange,
Scheiben) liegt im WorkoutSession-Target und wird über `WorkoutSessionController.apply(_:)` übernommen. Das Onboarding
(`OnboardingView`) erscheint einmal beim ersten Start. Im Partner-Modus hat jede Satzgruppe zusätzlich einen Satz mit
`participant == .partner`; er wird mit abgehakt, zählt aber nie in die Statistik.

**Stand M8 (Wrapped):** `WorkoutAnalytics.yearInReview(_:weeklyTarget:)` fasst ein Kalenderjahr zu `YearInReview` zusammen
(Trainings, Stunden, Volumen, Top-Übungen mit bestem 1RM, Bestleistungen, längster Streak, Lieblingszeit). Der Verlauf
zeigt das als Karten-Story (`WrappedView`, Button „Gravity Wrapped“ oben rechts).

**Gym-Auslastung** ist bewusst isoliert: Ändert das Gym seine Website, muss nur dieses eine Target angepasst werden.

**Kurzbefehl „Training starten“:** ein App Intent `StartWorkoutIntent` (optional mit Plan-Tag). Jonathan richtet in der Kurzbefehle-App eine Automation „NFC-Tag → Training starten“ ein. Später lassen sich darauf Siri-Befehle aufbauen.

---

## 6. Erweiterbarkeit

| Was | Wie es ergänzt wird |
|---|---|
| **Neue Auswertungs-Kachel** | Typ implementiert das Protokoll `DashboardTile` (Titel, Wert, Mini-Chart, Ziel-Route) und wird in einer Liste registriert. Dashboard, „Bearbeiten“ und Reihenfolge funktionieren automatisch (AN-01) |
| **Neuer Import** | Typ implementiert `WorkoutImporter` (Datei lesen → neutrale Import-Struktur). Zuordnung der Übungen, Duplikatprüfung und Speichern sind gemeinsam |
| **Neuer Übungstyp** | Neuer Fall in `ExerciseKind` plus passende Eingabe-Komponente im DesignSystem; Volumen- und 1RM-Regeln in der StrengthEngine |
| **Neue Berechnung** | Neue Datei in der passenden Engine mit Parametern als `struct` und eigenen Tests |
| **Neuer Bereich** (z. B. Ernährung, Schlaf) | Neues Feature-Target + Datenmodelle (hinzufügend) + Tab bzw. Kachel. Bestehender Code bleibt unberührt |
| **Apple Watch** | Eigenes Watch-Target, nutzt Domain, Engines, Persistence und WorkoutSession unverändert mit |

---

## 7. Qualität

- **Tests:** jede Formel aus `requirements.md` Abschnitt 4 hat Unit-Tests mit festen Beispielwerten; Importer werden mit Beispieldateien getestet; Schema-Migrationen werden getestet.
- **Previews:** jede View hat eine Preview mit Attrappen-Services und einer In-Memory-Datenbank mit Beispieldaten.
- **CI:** GitHub Actions baut und testet jeden PR. `main` bleibt immer baubar.
- **Stil:** SwiftLint/SwiftFormat mit gemeinsamer Konfiguration, damit Code aus parallelen Arbeitspaketen einheitlich aussieht.
- **Konventionen:** Dateien und Typen auf Englisch (Code), Oberflächentexte auf Deutsch über String Catalogs (`Localizable.xcstrings`).
- **Performance (Dezember 2026):**
  - Auswertungen nie direkt mit `WorkoutAnalytics(workouts:)` im `body` bauen, sondern `WorkoutAnalytics.cached(workouts)`. Eigene teure Ableitungen über `AnalyticsCache.shared.value("schlüssel", for: workouts) { … }` (Beispiel: `HistoryIndex`). Der Cache rechnet nur neu, wenn sich die Trainingsliste ändert oder `WorkoutHistoryRevision` eine Änderung am abgeschlossenen Verlauf meldet; Speichern im laufenden Training zählt nicht.
  - Lange Listen in `LazyVStack` und mit reinen Werten als Zeilen-Eingabe (z. B. `HistoryEntry`), damit Zeilen beim Neuzeichnen keine Sätze lesen.
  - Schnell wechselnde Werte (Puls, Timer, Live-Activity-Stand) nur in der kleinsten View lesen, die sie zeigt, nie im `RootView` oder in einer Seite mit vielen Karten (`LiveSetDock`, `WorkoutObservers`).
  - Tab-Startseiten hängen im `RootView` als eigene Views mit nur `AppContainer`/`AppRouter` als Eingabe (App/AppTabs.swift), damit SwiftUI sie beim Neuzeichnen des `RootView` überspringt.
  - Was die Übungskarten im Training je Zeichnen brauchen (letzte Einheiten, Schmerznotizen), cacht der `WorkoutEditor`.

---

## 8. Meilensteine

Jeder Meilenstein endet mit einer lauffähigen App auf Jonathans iPhone. Innerhalb eines Meilensteins sind die Arbeitspakete so geschnitten, dass sie **parallel** umgesetzt werden können (getrennte Targets, nur über Protokolle verbunden).

| # | Meilenstein | Arbeitspakete (parallelisierbar) | Anforderungen |
|---|---|---|---|
| **M0** | **Fundament** | A: Xcode-Projekt, Package-Struktur, CI, Linting · B: Domain + Persistence (Schema v1, CloudKit, Repositories) · C: DesignSystem (Farben, Kacheln, Pill-Navigation, Chart-Bausteine, Haptik) · D: App-Gerüst mit Tabs und Router | RA-*, NAV-01/04, NF-05/09 |
| **M1** | **Training loggen** | A: Übungen (anlegen, Suche, Favoriten, Varianten, Notizen) · B: Live-Workout (Sätze, Satztypen, Supersätze, Unilateral, Bodyweight+Zusatz, Cardio, letzte Werte, schnelle Eingabe) · C: WorkoutSession (Speichern, Wiederaufnahme, Pausentimer im Hintergrund, Mitteilungen) · D: Nachtragen und Verlauf-Liste | EX-01–04/08/11, WO-01–04/06–11/19–22, NAV-02/03 |
| **M2** | **Rechenkern** | A: StrengthEngine (1RM, Bestleistungen, Volumen) · B: ProgressionEngine (Overload, Aufwärmen, Plattenrechner, Kalibrierung, Geräte-Umrechnung, smarte Pausen, Deload) · C: RecoveryEngine · D: InsightsEngine (Score, Streaks, Wochenrückblick, Vergleich). Reine Logik, kann schon **parallel zu M1** starten | Abschnitt 4, EX-06 |
| **M3** | **Pläne** | A: Pläne, Splits, Supersätze im Plan · B: Mesozyklen und Vorlagen aus Verlauf · C: Im Training: „Gerät belegt“, Ersatzübung, Overload- und Aufwärm-Vorschläge, Platten-Eingabe, Kalibrierung | PL-*, WO-05/12–16/18, EX-05/07/10 |
| **M4** | **Körper und Health** | A: HealthService (lesen, schreiben, Outbox) · B: Körpergewicht, Körpermaße · C: Muskelregeneration, Muskel-Heatmap, Schmerznotizen | BO-*, DA-02/03 |
| **M5** | **Auswertungen** | A: Home-Dashboard mit `DashboardTile`-Registrierung · B: Kalender-Heatmap, Wochenrückblick, Trainingszeit · C: Übungs-Detailseite, Vergleich, Volumen pro Muskel, Session-Score, Deload-Hinweis | AN-01–11/13, EX-09 |
| **M6** | **System-Integration** | A: Live Activity + Dynamic Island · B: App Intent „Training starten“, Check-in-Erinnerung · C: Spotify-Steuerung · D: Gym-Auslastung | SY-*, WO-02 (Anzeige), WO-23 |
| **M7** | **Daten und Einstieg** | A: Import aus Apple Health · B: Backup/Export · C: Einstellungen, Onboarding, Trainingspartner-Modus | DA-06–08, SE-*, WO-17 |
| **M8** | **Gravity Wrapped und Feinschliff** | A: Wrapped-Story · B: Feinschliff, Barrierefreiheit, Performance | AN-12, NF-03/10 |

**Abhängigkeiten:** M0 zuerst. Danach laufen M1 und M2 parallel. M3–M5 bauen auf M1 und M2 auf und können untereinander parallel laufen. M6 und M7 brauchen nur M1 und können früh starten. Live Activity (M6-A) lohnt sich direkt nach M1, weil sie im Gym sofort hilft.

---

## 9. Offene Architekturfragen

| Frage | Vorschlag |
|---|---|
| Brauchen wir eine zweite iCloud-Datenbank für Backups? | Nein: JSON-Backup in iCloud Drive reicht (DA-08) |
| Wie werden Übungsnamen beim Import zugeordnet? | Normalisierte Namen + Synonymliste, Rest manuell im Import-Dialog; Zuordnung wird für spätere Importe gemerkt |
| Wird `Workout` aus HealthKit oder Gravity als führend betrachtet? | Gravity ist führend; Health-Workouts aus Gravity werden über die gespeicherte Health-ID erkannt und nicht doppelt importiert |
