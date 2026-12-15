# Gravity – Design-System: Regeln und Bausteine

Stand 07.12.2026. Gilt für alle Screens. Neue Screens werden nur aus diesen Bausteinen gebaut
(Code in `Packages/GravityKit/Sources/DesignSystem`). Wer davon abweicht, ergänzt zuerst diese Seite.

## 1. Farben

Palette eng an Bevel angelehnt (07.12.2026): neutrales Anthrazit als Grund, deutlich hellere Kacheln,
gedämpfte Pastell-Akzente statt greller Systemfarben. Nur die Hauptaktion bleibt im kräftigen Gravity-Rot.

| Token | Wert | Wofür |
|---|---|---|
| `background` | `#1F2024` | Seitenhintergrund |
| `hero` | `#292A30` | Kopf von Detailseiten, läuft in `background` aus |
| `surface` | `#33353C` | Kacheln, Panels, Karten |
| `surfaceElevated` | `#3E4048` | Elemente auf Kacheln: Eingabefelder, Symbolflächen, Balken-Spuren, aktive Pille |
| `panelBorder` | Weiß 3,5 % | feiner Rand um Kacheln |
| `textPrimary` / `textSecondary` / `textTertiary` | Weiß 100 / 62 / 45 % | Titel und Werte / Nebentext / Pfeile, Links, Hinweise |

Jede Farbe hat genau **eine** Aufgabe. Die drei Gruppen werden nie vermischt.

### Aktion – `GravityColor.Action`

| Token | Wofür | Nicht für |
|---|---|---|
| `Action.primary` (Akzent, Standard Rot `#FF3030`) | die **eine** Hauptaktion eines Screens (z. B. „Training starten“), Auswahl-Zustände, „Jetzt“-Markierung | Textlinks, „+“-Knöpfe, Häkchen, Datenreihen, Status, Wochentage/Datum/„heute“, Symbole in der Navigationsleiste, Hinweis-Banner |
| `Action.secondary` (helles Grau) | alle anderen Aktionen: „Bearbeiten“, runde Symbolknöpfe, Chips | – |
| `Action.destructive` | Löschen | – |

Pro Screen höchstens eine Fläche in `Action.primary`.

Wo Rot ausdrücklich **nicht** hingehört (Jonathans Feedback 07.12.2026):

- **Tage und Daten:** Wochentage, der heutige Tag und Datumszeilen (z. B. im Verlauf) sind nie rot. Heute =
  weiße Schrift, fett und/oder weißer Rahmen. Datumszeilen sind `textSecondary`.
- **Trainingstage in Kalender und Heatmap:** `Data.strength` in Stufen, nicht Akzent.
- **Navigationsleiste:** Profil-Knopf, X, ✓ und … sind weiß (`textPrimary`). Das ✓ eines Sheets ist kein
  roter Knopf; die Hauptaktion steht im Inhalt.
- **Erledigte Sätze:** gefüllter Kreis in `Status.success` (Grün), nicht Gelb/Orange und nicht Rot.
- **Hinweis-Flächen** wie die Spind-Erinnerung: normale Fläche (`.panelSurface()`), Größe macht die Wirkung,
  nicht die Farbe.
- `PanelAddRow`, Quick-Chips („Wie letztes Mal“, „+2,5 kg“) und Textknöpfe wie „Aufräumen“: `Action.secondary`
  bzw. `textPrimary`.

### Status – `GravityColor.Status`

| Token | Bedeutung | Beispiele |
|---|---|---|
| `Status.success` (Salbeigrün `#7BC290`) | gut, Ziel erreicht | voll erholt, Wochenziel geschafft, Verbesserung (+) |
| `Status.warning` (Amber `#F2A842`) | Achtung, Zwischenzustand | erholt sich, Aufwärmsatz, aktive Schmerznotiz |
| `Status.alert` (Rot `#EA4B46`) | kritisch, schlechter | frisch belastet, Verschlechterung (−), Fehler |
| `Status.neutral` (Grau) | kein Befund, Ausgangszustand | „Keine Schmerznotizen“, „Noch kein Wert“ |

Statusfarben nur, wenn wirklich etwas bewertet wird. Ein leerer oder normaler Zustand ist `neutral`, kein Grün.
Regeneration: `GravityColor.recovery(percent:)` liefert die passende Statusfarbe (< 40 % alert, < 80 % warning, sonst success).

### Datenkategorie – `GravityColor.Data`

| Token | Kategorie |
|---|---|
| `Data.strength` (Neon-Orange `#FF6A2B`) | Krafttraining: Volumen, Gewichte, Sätze, Score, Trainingstage |
| `Data.cardio` (Cyan `#00D1FF`) | Cardio, Puls |
| `Data.body` (Blau `#5E6BFF`) | Körperwerte: Gewicht, Körperfett, Maße |
| `Data.occupancy` (Violett `#B15CFF`) | Gym-Auslastung |
| `Data.records` (Pink `#FF4FA3`) | Bestleistungen, Rekorde, Wrapped |
| `Data.comparison` (Grau transparent) | Vergleichslinien, inaktive Segmente |
| `Data.protein` (Gold `#FFD23F`) | Protein, Ernährung |
| `Data.sleep` (Indigo `#7C6BFF`) | Schlaf, Schlaffenster, Regelmäßigkeit |

Datenfarben färben Diagramme, Symbole und eine Einordnung in der Unterzeile, **nicht** Kacheltitel (die sind weiß). Sie bewerten nie etwas: „Wenig los“ in der Auslastung ist
`Data.occupancy`, nicht Grün. Schnellaktionen bekommen die Farbe der Kategorie, die sie anlegen
(Gewicht, Körperfett und eigenes Maß alle `Data.body`).

Die älteren Namen (`GravityColor.strength`, `.recovery`, `.warning`, `.positive`, `.highlight` …) zeigen auf diese Tokens,
damit laufende Arbeit weiter baut. Neuer Code nimmt die Gruppen; alte Stellen werden beim Anfassen umgestellt.

## 2. Unterer Rand: Tab-Leiste und schwebende Knöpfe

- `GravityScreen`, `DetailScreen` und `GravityList` setzen `floatingControlsInset()` selbst: ein Puffer
  (`GravitySpacing.scrollEndPadding`) unter dem letzten Element und ein weicher Verlauf (`bottomFadeHeight`)
  über der Tab-Leiste. Text und Kartenkanten laufen so nie hart unter Tab-Leiste oder Such-Knopf.
- Eigene `ScrollView`s unter der Tab-Leiste rufen `.floatingControlsInset()` einmal auf.
- Schwebende Leisten im Inhalt (`BottomActionBar`, Satzleiste) kommen per `.safeAreaInset(edge: .bottom)`,
  nie per `overlay`, damit der Inhalt darüber scrollt.

## 3. Kopfbereich

| Art des Screens | links | rechts |
|---|---|---|
| Tab-Startseite (Home, Training, Verlauf, Körper) | nichts | nur der Profil-Knopf (setzt `RootView`) |
| gepushte Seite | System-Zurück | höchstens **eine** direkte Aktion (`ScreenActionToolbarItem`) und/oder `MoreMenuToolbarItem` (…) |
| Sheet (modal) | `CloseToolbarItem` (X) | `ConfirmToolbarItem` (✓), nur wenn es etwas zu sichern gibt |
| Vollbild (laufendes Training, Wrapped) | eigener Kopf im Inhalt | – |

- Aktionen einer Tab-Startseite stehen im Inhalt: `ActionChipRow` oben, auf Home runde `ActionCircle`s in einer `ActionCircleRow` (alle ohne Wischen sichtbar) oder `SectionHeader` mit rundem „+“.
- Mehr als eine Nebenaktion → alle ins …-Menü. Löschen steht immer im …-Menü, als letzte Zeile.
- `ConfirmToolbarItem` zeigt ein Häkchen. Text nur, wenn der Titel Information trägt („Weiter“, „Hinzufügen (3)“).
- Eingabe-Sheets: `CloseToolbarItem("Abbrechen")` (VoiceOver sagt „Abbrechen“, sichtbar ist das X).
- Eingabe-Sheets öffnen in voller Höhe (`.gravityFormSheet()`), damit oben kein unruhiger Screen durchscheint. Halbhohe Sheets nur für reine Infos oder Zahlenfelder.

### 3.1 Hintergrund und Aufbau von Übersichten (Skills-Look)

Jonathan mochte Hintergrund und Aufbau des Skill-Baums so sehr, dass alle Übersichten ihn übernehmen (Dezember 2026):

- **Sternenhimmel**: Übersichten (`GravityScreen`, also alle Tab-Startseiten, Skills, Kalender, Suche, Einstellungen) liegen auf `ScreenBackdrop.overview`: Sternenhimmel, solange die Einstellung „Sternenhimmel“ (Darstellung, `showsStarField` in der Umgebung, Standard an) an ist; sonst der Look davor mit grauer Kopf-Fläche und deckenden Panels. Skills, Ziele und Abzeichen nutzen `.starField` und haben immer Sterne samt durchscheinenden Panels, egal wie die Einstellung steht (`GravityScreen(backdrop: .starField)` setzt dafür `.starFieldLook()`; Skeleton: `SkeletonGate(…, backdrop: .starField)`). Der Kopfbereich steht direkt auf den Sternen, ohne graue Kopf-Fläche. Listen mit Wisch-Aktionen nutzen `GravityList(backdrop: .overview)` (Übungen, Archiv, Bibliothek). Eigene ScrollViews: `.screenBackground()`.
- **Sterne scrollen mit** (15.12.2026): Der Himmel ist endlos und wandert 1:1 mit dem Inhalt, ein Stern bleibt hinter demselben Text. Dafür `.screenBackground(...)` direkt an die `ScrollView`/`List` hängen (liest den Scroll-Stand über `onScrollGeometryChange`). `StarField` kachelt ein einmal gezeichnetes, nahtloses Himmelsstück (`StarTileCache`, 900 pt hoch) und verschiebt es nur. Look: Variante B, etwas dunkler und leicht unscharf (`StarFieldStyle.standard`).
- **Einfarbig** (`.plain`) bleiben Detailseiten (`DetailScreen`, Kopfbereich ohne eigene Fläche direkt auf dem Hintergrund, Dezember 2026), Formulare (`GravityForm`) und das laufende Training. Skeletons folgen automatisch der fertigen Seite.
- **Kopf einer Übersicht**: große Zahl mit Einheit über `HeroCount` („12 von 40 Stufen“, „86 Übungen“), darunter eine Zeile: grau als Hinweis oder mit Symbol in `GravityColor.highlight` für einen neuen Erfolg. In einer `GravityList` mit `.listHeaderRow()`.
- **Abschnittstitel ohne Symbol**: Jonathan will keine Symbole vor Überschriften (nur der Skill-Baum behält seine Bereichs-Symbole). In Listen `Section { … } header: { SectionTitle(_:) }`.
- **Umschalten**: Einstellungen › Darstellung › „Sternenhimmel“. Neue Bausteine lesen dafür `@Environment(\.showsStarField)`; `.panelSurface()` ohne `fill` und `GravityList` folgen automatisch.
- **Beschriftungen in Diagrammen**: Text nie auf Linien oder Balken legen. Listen mit Namen (z. B. Sätze je Muskel) als `LabeledBarList` (Name und Wert über dem Balken, optional Vergleichsstrich), Hilfslinien wie Durchschnitt oder Ziel mit `ChartLegendItem` über dem Diagramm beschriften statt per `.annotation` auf der Linie.
- **Flächen**: Panels und Karten nutzen mit Sternen `GravityColor.panelFill` (leicht durchscheinend, wie die Skill-Karten), ohne Sterne deckend `surface`.

### 3.2 Kopf und Bedienung von Detailseiten (Varianten-Runde, 9. Dezember 2026)

- `DetailHeader`: großer Wert, darunter optional `change:` als `ChangePill` („▲ 0,6 kg“) mit `changeCaption` („im Zeitraum“, „zum Zeitraum davor“), dann Datum/Zeitraum und rechts die Einordnung.
- `TimeRangeBar`: Text-Reiter, der gewählte weiß unterstrichen; keine Pfeile, seitlich wischen blättert einen Zeitraum vor oder zurück.
- `MetricStrip`: alle Kennzahlen als 2×2-Raster, die gewählte mit weißem Rand; Veränderung klein rechts neben dem Titel.
- Wochenvergleich-Kacheln (letzte 7 Tage gegen die 7 davor): Veränderung als kleine Pille neben dem Wert (`GravityTile(change:)`), Unterzeile „Grau = 7 Tage davor“.

## 4. Flächen: Panel oder Karte

| Ebene | Baustein | Wann |
|---|---|---|
| 0 – Seite | `GravityColor.background`, Kopf `HeroBackground` | – |
| 1 – Panel | `GravityPanel`, `GravityList`/`GravityForm` | **mehrere Zeilen gleicher Art**: Einstellungen, Listen, Kennzahlen ohne Diagramm. Ein Container, getrennt durch feine Linien (`GravityColor.hairline`). |
| 2 – Kachel / Karte | `GravityTile` in `TileGrid`, `GravityCard` in `GravityCardStack` | **Kennzahlen mit Diagramm** (Kachel, zwei Spalten) und **eigenständige Objekte**, die man öffnet oder startet (Karte): Plan, Training, Übung. Immer einzeln mit `GravitySpacing.tileGap` (12 pt) Abstand. |
| 3 – Element auf Fläche | `GravityColor.surfaceElevated` | Eingabefelder, Symbolhintergründe, aktive Pille |

Ausnahme `StatGrid` (große Kennzahlen in zwei Spalten, z. B. Zusammenfassung, Session-Detail): offen wie bei Bevel,
eine Fläche ohne Trennlinien und ohne sichtbar leere Zelle.

Alle Panels und Karten haben dieselbe Fläche (`.panelSurface()`: `surface`, Radius `GravityRadius.tile`, feiner Rand).
Keine selbst gebauten `.background(GravityColor.surface, in: …)` für Panels oder Karten.

### Design-Runde 4 (13.12.2026)

Gewählt und fest umgesetzt: Zweitknöpfe nur mit weißer Kontur (`.gravityOutline`, Hauptaktion `.gravityFilled`, Chips und runde Symbol-Knöpfe ebenso, `GravityColor.outline`), Abschnittstitel als kleine Versalien (`SectionTitle`), leuchtende Linie mit Orbit-Endpunkt (`LineGlowLayer`, `GlowingEndpoint`), Home-Kopf mit Begrüßung und „Heute dran“ (`HomeGreeting`, `UpNextCard`, `GravityScreen(showsLargeTitle: false)`), Wochenstreifen mit Plan-Kürzel (`DayPillStrip.Day.label`), Satzfelder mit Kontur (`ValueField`), Pause als großer Ring mit −15 s/+15 s/Weiter und kleiner Satzvorschau (`CurrentSetDock`), Zusammenfassung als Missionsbericht (`MissionReport.swift`).

Entscheidungen nach dem Test (13.12.2026), keine Umschalter mehr:
- Hintergrund: echtes Schwarz (OLED), `GravityColor.background` = `.black`.
- Schrift: Sora (`GravityTypeface`, Dateien und Lizenz in DesignSystem/Resources/Fonts). Texte immer mit `.font(.gravity(.headline, weight: .semibold))` bzw. `.font(.gravity(size:weight:))`, nie `.font(.headline)`, `.system(...)` oder angehängtes `.weight(_:)`/`.bold()`. `design: .rounded` wird durch Sora ersetzt, `.monospaced` bleibt Systemschrift. Stories nutzen `StoryFont` (seit Runde 5 ebenfalls Sora fett).
- Flächen: überall Eckmarken (`panelSurface()`, `GravityColor.cornerMark`). Eine Fläche nie mit `clipShape` in Kachel-Rundung beschneiden, sonst verschwinden die Marken. Neue Karten und Kacheln immer über `panelSurface()`, `GravityTile`, `GravityPanel`, `TileGrid` bauen.
- Tab-Leiste: Glas-Leiste von iOS 26.
- Menü der Einstellungen als Kacheln mit Eckmarken (`MenuTileGrid`/`MenuTile`); Symbole in Zeilen (`PanelIcon`) nur farbig, ohne Fläche oder Kreis.
- Sternenhimmel: Einstellung gilt überall (an = alle Seiten mit Sternen, aus = nirgends, auch nicht bei Skills). Seiten-Hintergründe deshalb mit `.screenBackground(...)`, nicht `.background(GravityColor.background)`.

### Design-Runde 5 (13.12.2026)

Gewählt: 1B, 2B, 3B, 4A, 5A, 6B, 7B, 8B, 9B, 10B, 11B, 12A.
- Trend-Pillen (`ChangePill`) nur mit farbigem Rand, keine graue Kapsel.
- Eingaben, Chips, Tasten von Ziffernblöcken: Kontur statt grauer Fläche, Auswahl weiß gefüllt. Dafür `.outlineBackground(shape)` und `.selectableOutlineBackground(isSelected, in: shape)` (DesignSystem/Surface/OutlineBackground.swift), nie `.background(GravityColor.surfaceElevated, in: …)` für antippbare Dinge. `surfaceElevated` bleibt nur für Spuren von Balken und Ringen.
- Datenfarben leuchtend (Neon, Tabelle oben; `Status.success` `#00E08A`, `Status.warning` `#FFB800`). Ausnahme 3D-Körper (12A): Muskeln und Regenerations-Legende behalten die ruhigen Töne über `GravityColor.bodyModelRecovery(percent:)`, Belastung über `LoadLegend.color`.
- Skeletons: Flächen mit Eckmarken (`panelSurface()`), Platzhalter-Striche pulsieren (`skeletonShimmer()`).
- Satzleiste im Training (`CurrentSetDock`): schwarz mit Eckmarken, Zweitknöpfe mit Kontur, kein Glas.
- Widgets und Live Activities wie die App: Schwarz, Sterne, Eckmarken, Sora (`WidgetStyle.swift` in der Extension, Schriften in Extensions/GravityLiveActivity/Fonts und `UIAppFonts`). Farben dort von Hand gleich zu `GravityColor` halten.
- Stories/Wrapped: Sora fett, bunte Verläufe bleiben.
- Verlauf: Kalender als Sternkarte (Trainingstage leuchten, `HeatmapColor.glow`), jede Einheit als eigene Zeile mit Eckmarken.
- Bewegung: Kennzahlen zählen beim ersten Erscheinen hoch (`CountUpText`), Linien laufen von links ein (`.drawOnAppear()`); beides aus bei „Bewegung reduzieren“.

### Design-Review 15.12.2026 (Runde 6)

Bilder: project-files/eigenes-design/runde-6. Gewählt: 1C, 2A, 3B, 4C, 5C, 6B, 7C, 8D.
- **Home als Reiter (1C):** Unter dem Heute-Teil wählt eine Pillen-Reihe (`PillSelector`) den Bereich, darunter stehen nur dessen Kacheln (`DashboardSectionTabs`). Seitlich wischen wechselt den Bereich, die Wahl bleibt gespeichert (`dashboard.selectedSection`). Die Bereitschaft steht immer über den Reitern. Reihenfolge und Ausblenden weiter über „Dashboard anpassen“.
- **Kacheln immer gefüllt (3B):** `MiniBarChart` zeichnet leere Zeiträume als grauen Stummel; Session-Score mit nur einem Training zeigt einen Balken auf der 0–100-Skala.
- **Vorwert statt Legende (4C):** Wochenvergleich-Kacheln schreiben „davor 530 kg“ in die Unterzeile (`WeekProgress.subtitle(fallback:format:)`), nicht mehr „Grau = 7 Tage davor“.
- **Kacheln ohne Daten (5C):** `PendingTile` statt „–“: sagt, ab wann es losgeht („Nach dem 1. Training“, „Ab 1. Januar“, „Noch kein Pull“), mit weißem Fortschrittsbalken.
- **Eckmarken (6B):** 45 % Weiß, 20 pt lang, 1,8 pt breit (`GravityColor.cornerMark`, `CornerMarks`, Widgets in `WidgetStyle.swift` gleich halten).
- **Training-Tab (7C):** `WeekPlanCard` zeigt die Woche als Liste Mo–So (erledigt mit Haken, Ruhetag grau, geplanter Plan-Tag). Der nächste offene Tag trägt „Pull ⌄“ und „Starten“; ist die Woche voll, steht er als „Als Nächstes“ darunter. Leere Tage antippen plant einen Ruhetag.
- **Schnellzugriff (8D):** In „Heute dran“ zwei Kontur-Chips: „Anderes Training ⌄“ (Frei, Cardio, Pläne) und „Gewicht“. Die Kreis-Reihe erscheint nur noch ohne Plan.
- `PillSelector` folgt jetzt auch der Kontur-Regel (ungewählt nur Rand).

### Kacheln (`GravityTile`, `TileGrid`)

Vorbild ist Bevels Fitness-Übersicht. Nachgebaut wird nur der Stil; keine Bevel-Logos, -Namen oder -Grafiken.

- **Raster:** `TileGrid` stellt Kacheln in zwei Spalten, jede einzeln mit eigener Fläche, 12 pt Abstand
  waagerecht und senkrecht. Kacheln einer Zeile sind gleich hoch. Keine Trennlinien zwischen Kacheln.
- **Aufbau einer Kachel:** Titel weiß (`tileTitle`, 16 pt halbfett) mit grauem Pfeil `→` rechts, darunter der
  Wert (`tileValue`, 22 pt halbfett, SF Pro, nicht Rounded), darunter die Unterzeile (`tileSubtitle`).
- **Unterzeile:** ohne `subtitleColor` eine weiße Beschriftung („Letztes Training“, „Diese Woche“); mit Farbe eine
  Einordnung („Gut“, „+8 % zur Vorwoche“, „Neuer Bestwert“), Status- oder Datenfarbe.
- **Liniendiagramm** (`MiniLineChart`): läuft bis an den linken, rechten und unteren Kachelrand, weiche Fläche in der
  Linienfarbe darunter, rechts endet die Linie mit dem leuchtenden Endpunkt (`GlowingEndpoint`). Vergleichsreihe als
  durchgezogene graue Linie (`Data.comparison`), nicht gestrichelt. Der Endpunkt sitzt immer ganz rechts: Die
  Vergleichsreihe endet, wo die eigene Linie endet, und Zeitreihen laufen bis heute (Wochenvergleich = letzte 7 Tage
  gegen die 7 Tage davor, keine Kalenderwoche, die am Montag nur einen Punkt hätte).
- **Balken und Fortschritt** (`MiniBarChart`, `MiniProgressBar`) bleiben im Innenabstand. Balken-Spur = `surfaceElevated`.
- Derselbe `GlowingEndpoint` markiert den aktuellen Wert in `DetailChart`.
- **Abschnittsüberschrift** (`SectionHeader`): Titel groß und weiß; eine Textaktion wie „Bearbeiten“ ist ein dezenter,
  unterstrichener grauer Link (`textTertiary`), kein farbiger Knopf.
- Große Zahlen in Kacheln, Kopf (`heroValue`) und Kennzahlen (`metricValue`) sind schlichtes SF Pro halbfett.
  Die Rounded-Schrift bleibt nur noch bei Eingaben und Timern im Training, bis diese Screens angefasst werden.

## 5. Beschriftungen und Pillen

- `ActionChipRow`: Passen alle Pillen in die Breite, stehen sie fest. Sonst scrollt die Reihe, und rechts blendet ein
  Verlauf aus, solange noch mehr kommt. Pillen-Titel werden nie abgeschnitten; ein bis zwei Wörter.
- Kacheltitel (`GravityTile`) und Untertitel umbrechen auf zwei Zeilen statt „…“.
- `DetailHeader`: Unterzeile darf zwei Zeilen haben, die Bewertung rechts bleibt ganz.
- `PanelRow`: Wert rechts bleibt ganz, der Titel bricht um.
- Zahlenwerte (große Werte) dürfen mit `minimumScaleFactor` schrumpfen, Text-Labels nicht.
- Wenn ein Label trotzdem nicht passt: kürzer formulieren, nicht abschneiden.
- Balken mit Beschriftung (z. B. Muskeln, Volumen je Übung): `LabeledBarList` im Verlauf – Name und Wert mit Einheit
  („3 Sätze“, „1.240 kg“) stehen über dem Balken, nie als gequetschte Achsenbeschriftung daneben.

## 6. Listen von Trainings (Verlauf)

- Gruppiert nach Tag als Zeitleiste: links Punkt und Linie, rechts die Tagesüberschrift einmal (grau, nie rot), darunter die Einheiten mit Symbol in einem Panel mit Uhrzeit.
- Kalender: Monat mit Kreisen (nur Trainingstage gefüllt, heute weißer Ring), Jahr als zwölf Mini-Monate aus Punkten; darunter vier Kennzahlen (Tage, Zeit, Volumen, Sätze) mit kleinem Dreieck zum Vorzeitraum.
- Training im Detail: Kraft mit Volumen groß, Score-Pille und Muskelkarte (`MuscleLoadFigure`) rechts; Cardio mit Dauer, Distanz und Tempo als drei Zahlen, darunter der Pulsverlauf aus Apple Health.
- Kennzahlen je Art immer gleich: Kraft „Uhrzeit · Dauer · Sätze · Volumen“ (auch 0 kg), Cardio „Uhrzeit · Dauer · Distanz“.
- Kennzeichen hinter dem Titel als graue Kapsel (`WorkoutTag`): „abgebrochen“, „kurz“ (live, unter 5 min, `Workout.isShortSession`),
  „nachgetragen“. Kurzeinheiten lassen sich ausblenden; sie zählen trotzdem in den Kennzahlen.
- Cardio-Einheiten (`Workout.isCardioSession`) zeigen Dauer, Distanz und Tempo statt Arbeitssätzen, Volumen und „Satz“-Zeilen.
- Kacheln mit 0 (z. B. „0 Bestleistungen“) werden weggelassen, nicht mit „Diesmal keine“ gefüllt.

## 7. Texte: Zählwörter und Zeichen

- Jede Anzahl mit Zählwort läuft über `GravityFormat.count(n, "Einzahl", "Mehrzahl")`: „1 Trainingstag“,
  „3 Trainingstage“, „1 Übung“, „0 Sätze“. Nie `"\(n) Übungen"` direkt schreiben.
- Läuft gerade etwas oder öffnet ein Menüpunkt einen Dialog: Auslassungspunkte direkt am Wort, ohne Leerzeichen
  („Verbinde…“, „Training beenden…“). Ein Leerzeichen davor nur, wenn Wörter weggelassen werden
  („Push, Pull, Beine …“).
- Immer das echte Zeichen `…`, nie drei Punkte `...`.

## 8. Übungs-Vorschaubilder (Muskelkarte)

- Jede Übung zeigt `ExerciseThumbnail(primary:secondary:kind:size:)` (DesignSystem/Components/MuscleMap): Ausschnitt einer flachen Mini-Figur, Hauptmuskeln in `Data.strength`, Nebenmuskeln blass, Rest neutral grau. Keine SF-Symbole für Geräte als Übungsbild.
- Ansicht (vorn/hinten) und Ausschnitt (Ober-, Rumpf-, Unterkörper) wählt `MuscleMapLayout` aus den Muskeln; Hauptmuskeln zählen doppelt.
- Cardio-Übungen zeigen das Lauf-Symbol in `Data.cardio`.
- Form der Figur ändern: Koordinaten in `MuscleMapFigure` (Raster 24 × 48) anpassen.

## 9. Laden: Startbildschirm und Skeletons

- **Nie schwarz oder leer.** Beim App-Start zeigt das System-Startbild (`UILaunchScreen` in Config/Info.plist: Farbe `LaunchBackground` = `GravityColor.background`, Bild `LaunchLogo`) das Logo. Danach übernimmt `GravitySplash` über `.launchSplash()` an derselben Stelle, blendet „Gravity“ darunter ein und verschwindet, sobald die erste Seite steht. Das Logo-Bild erzeugt `tools/app-icon/launch.js` (112 pt, muss zu `GravitySplash.logoSize` passen).
- **Jede Seite mit Daten startet als Skeleton** (DesignSystem/Skeleton): `SkeletonGate(.layout, title: "…") { page }` zeigt sofort `SkeletonScreen` und baut die echte Seite im nächsten Frame, dann blendet sie weich über. Der Titel wird übergeben, damit die Navigationsleiste nicht springt.
  - `.dashboard`: Tab-Start mit Kopf und Kacheln (Home, Körper)
  - `.list`: Tab-Start mit Kopfkarte und Listen-Panels (Verlauf, Training, Suche, Kalender)
  - `.detail`: Detailseite mit Wert, Diagramm, Kennzahlen (alle `DetailScreen`-Seiten)
  - `.cards`: gestapelte Übungskarten (Live-Training)
- **Einzelne Werte, die später kommen** (Apple Health, Gym-Auslastung): `.skeleton(isLoading)` auf den Bereich statt `ProgressView` oder „…“. Eigene Platzhalter aus `SkeletonBlock`, `SkeletonCircle`, `SkeletonTile`, `SkeletonRowsPanel`, `SkeletonPanel` bauen und einmal `.skeletonShimmer()` darüberlegen.
- Kein Drehrad (`ProgressView`) für Seiteninhalte. Ausnahme: kurze Aktionen in Knöpfen (z. B. Spotify verbinden).

## 10. Stories (Gravity Wrapped, Wochen-Rückblick)

- Rückblicke als Story bauen auf `StoryPager` (DesignSystem/Story) auf: Vollbild-Farbseiten, vertikal wischen, Antippen blättert weiter, Kopfzeile mit Fortschritt und Schließen. Die Seiten zeichnen nur ihren Inhalt und bekommen `isActive`, damit Zahlen und Grafiken erst loslaufen, wenn die Seite im Bild ist.
- Bausteine: `StoryTheme` (Seitenfarben), `StoryEyebrow`, `StoryNumber` (zählt hoch), `StoryFont`, `.storyReveal(_:delay:)`, `StoryFactRow`, `StoryColumns`, `StoryShareBar`, `StoryEmojiPile` + `StoryComparison.volume`, `StoryCapsuleLabel` und `StoryShareImage` für die Teilen-Karte auf der letzten Seite.
- Einstieg Wrapped im Verlauf: `StoryTeaserCard`, farbiger Verlauf in Story-Farben mit großem Titel, Zahlenzeile und weißem „Ansehen“.
- Hier sind kräftige Farben ausdrücklich erlaubt; die Farbregeln aus Abschnitt 1 gelten für die normale App, nicht für Story-Seiten.
- Wochen-Rückblick (AN-15): `WeekStoryView` in HomeFeature/WeekStory, Daten aus `WorkoutAnalytics.weekInReview`. Home-Karte nur sonntags und montags, bis sie angesehen oder ausgeblendet ist.

## 11. Eingaben, Auswahl und Menüzeilen (Variantenwahl 09.12.2026)

- **Umschalter in Übersichten** sind Pillen (`PillSelector`, gewählt weiß), keine segmentierten Picker. Beispiele: Regeneration/Belastung, Suchfilter.
- **Zahlen eintragen** (Körpergewicht, Maße): große Zahl (`BigValueDisplay`) über dem eigenen Ziffernfeld (`DecimalKeypad`), letzter Wert grau als Platzhalter. Mehrere Maße nacheinander: ein Schritt je Maß mit „Zurück“ und „Weiter/Überspringen“.
- **Mehrere Aktionen eines Bereichs** hinter einem Knopf „Eintragen“ (`Menu`), nicht als Chip-Reihe.
- **Menüzeilen** in den Einstellungen zeigen rechts ihren Stand (`PanelLinkRow(value:)`); Verbindungen mit Statuspunkt (`valueColor`, grün = an, grau = aus).
- **Profil**: `ProfileAvatar` (Initiale im Kreis) als Profil-Knopf oben rechts und in der Profilkarte; Name unter `ProfileSettings.nameKey`.
- **Hantelscheiben** von vorne: `PlateDisc` (Wettkampffarben, Gewicht in der Mitte).
- **Fließende Chips** (z. B. Vorschläge): `FlowLayout` aus DesignSystem/Layout.
