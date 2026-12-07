# Gravity – Design-System: Regeln und Bausteine

Stand 07.12.2026. Gilt für alle Screens. Neue Screens werden nur aus diesen Bausteinen gebaut
(Code in `Packages/GravityKit/Sources/DesignSystem`). Wer davon abweicht, ergänzt zuerst diese Seite.

## 1. Farben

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
| `Status.success` (Grün) | gut, Ziel erreicht | voll erholt, Wochenziel geschafft, Verbesserung (+) |
| `Status.warning` (gedämpftes Amber) | Achtung, Zwischenzustand | erholt sich, Aufwärmsatz, aktive Schmerznotiz |
| `Status.alert` (Koralle) | kritisch, schlechter | frisch belastet, Verschlechterung (−), Fehler |
| `Status.neutral` (Grau) | kein Befund, Ausgangszustand | „Keine Schmerznotizen“, „Noch kein Wert“ |

Statusfarben nur, wenn wirklich etwas bewertet wird. Ein leerer oder normaler Zustand ist `neutral`, kein Grün.
Regeneration: `GravityColor.recovery(percent:)` liefert die passende Statusfarbe (< 40 % alert, < 80 % warning, sonst success).

### Datenkategorie – `GravityColor.Data`

| Token | Kategorie |
|---|---|
| `Data.strength` (Orange) | Krafttraining: Volumen, Gewichte, Sätze, Score, Trainingstage |
| `Data.cardio` (Türkis) | Cardio, Puls |
| `Data.body` (Blau) | Körperwerte: Gewicht, Körperfett, Maße |
| `Data.occupancy` (Violett) | Gym-Auslastung |
| `Data.records` (Pink) | Bestleistungen, Rekorde, Wrapped |
| `Data.comparison` (Grau transparent) | Vergleichslinien, inaktive Segmente |

Datenfarben färben Kacheltitel, Diagramme und Symbole. Sie bewerten nie etwas: „Wenig los“ in der Auslastung ist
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

- Aktionen einer Tab-Startseite stehen im Inhalt: `ActionChipRow` oben oder `SectionHeader` mit rundem „+“.
- Mehr als eine Nebenaktion → alle ins …-Menü. Löschen steht immer im …-Menü, als letzte Zeile.
- `ConfirmToolbarItem` zeigt ein Häkchen. Text nur, wenn der Titel Information trägt („Weiter“, „Hinzufügen (3)“).
- Eingabe-Sheets: `CloseToolbarItem("Abbrechen")` (VoiceOver sagt „Abbrechen“, sichtbar ist das X).
- Eingabe-Sheets öffnen in voller Höhe (`.gravityFormSheet()`), damit oben kein unruhiger Screen durchscheint. Halbhohe Sheets nur für reine Infos oder Zahlenfelder.

## 4. Flächen: Panel oder Karte

| Ebene | Baustein | Wann |
|---|---|---|
| 0 – Seite | `GravityColor.background`, Kopf `HeroBackground` | – |
| 1 – Panel | `GravityPanel`, `TileGrid`, `GravityList`/`GravityForm` | **mehrere Werte gleicher Art**: Kennzahlen, Einstellungen, Listen. Ein Container, getrennt durch feine Linien (`GravityColor.hairline`). |
| 2 – Karte | `GravityCard` in `GravityCardStack`, einzelne `GravityTile` | **eigenständige Objekte**, die man öffnet oder startet: Plan, Training, Übung. Einzeln, `GravitySpacing.tileGap` Abstand. |
| 3 – Element auf Fläche | `GravityColor.surfaceElevated` | Eingabefelder, Symbolhintergründe, aktive Pille |

Ausnahme `StatGrid` (große Kennzahlen in zwei Spalten, z. B. Zusammenfassung, Session-Detail): offen wie bei Bevel,
eine Fläche ohne Trennlinien und ohne sichtbar leere Zelle.

Alle Panels und Karten haben dieselbe Fläche (`.panelSurface()`: `surface`, Radius `GravityRadius.tile`, feiner Rand).
Keine selbst gebauten `.background(GravityColor.surface, in: …)` für Panels oder Karten.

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

- Gruppiert nach Tag: Tagesüberschrift einmal (grau, nie rot), darunter die Einheiten in einem Panel mit Uhrzeit.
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
