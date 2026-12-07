# Gravity – Design-Dokument

> Stand: 03.12.2026 · Status: **Abgestimmt** (noch kein App-Code)
>
> Dieses Dokument hält die Design-Vorgaben und Feature-Entscheidungen für Gravity fest.
> Darauf bauen [`requirements.md`](requirements.md) (Anforderungen) und
> [`architecture.md`](architecture.md) (Architektur und Meilensteine) auf.

**Legende**

| Markierung | Bedeutung |
|---|---|
| ✅ **Festgelegt** | Von Jonathan gewünscht, wird umgesetzt |
| ⏳ **Später** | Gewünscht, aber nicht in Version 1 bzw. niedrige Priorität |
| 💡 **Vorschlag, offen** | Idee, noch nicht bestätigt |
| ❓ **Offene Frage** | Muss noch geklärt werden |

---

## 1. Produktrahmen

| Thema | Vorgabe | Status |
|---|---|---|
| Plattform | iPhone, nativ mit **SwiftUI** | ✅ |
| Nutzer | Persönliche App, nur für Jonathan | ✅ |
| Sprache der App | Deutsch | ✅ |
| Apple Health | Lesen und Schreiben (Workouts, Körpergewicht, Herzfrequenz, Energie), wenn möglich | ✅ |
| Sync | iCloud-Sync zwischen Geräten, wenn möglich | ✅ |
| Anspruch | Alle Features bekannter Gym-Apps in einer App vereinen; alle bekannten Features direkt einbauen | ✅ |
| Fokus Version 1 | **Nur Gym**: Kraft, Cardio, Körper. Ernährung, Schlaf/HRV u. ä. kommen frühestens später | ✅ |

## 2. Funktionale Kernbereiche (bisherige Anforderungen)

| Bereich | Inhalt | Status |
|---|---|---|
| Krafttraining | Übungen, Sätze, Wiederholungen, Gewicht | ✅ |
| Cardio | Dauer, Distanz, Energie, Herzfrequenz (auch aus Apple Health) | ✅ |
| Körpergewicht | Gewicht tracken, Trend anzeigen | ✅ |
| Trainingspläne & Splits | Pläne anlegen und nach Split trainieren | ✅ |
| Freies Loggen | Training ohne Plan spontan erfassen | ✅ |
| Auswertungen | Umfang wie in diesem Dokument beschrieben; Jonathan meldet, wenn etwas fehlt | ✅ |
| Muskelregeneration | Eigene Ansicht zum Erholungsstand je Muskelgruppe | ✅ |

---

## 3. Referenz-Screenshots

### 3.1 Schnellzugriff oben und schwebende Navigation unten

<img src="design/references/01-schnellzugriff-und-navigation.jpg" alt="Referenz 1" width="280">

Der Screenshot stammt aus einer anderen App. Übernommen werden **nur die Layout-Muster**, keine Inhalte, Marken oder Grafiken.

**Was übernommen wird (✅):**

- **Schnellzugriffs-Liste oben:** ein 2-spaltiges Raster aus flachen, breiten Kacheln
  (ca. 8 Stück). Jede Kachel hat links ein kleines Bild bzw. Icon und rechts einen kurzen Titel.
  Die Kacheln sind leicht eingefärbt (eigene Akzentfarbe pro Eintrag) und haben stark abgerundete Ecken.
  - Für Gravity z. B.: zuletzt genutzte Pläne/Splits, „Freies Training“, „Gewicht eintragen“,
    Lieblingsübungen, „Cardio starten“.
- **Großer Seitentitel** links oben, rechts davon ein kompakter Button (Menü/Profil) in Pill-Form.
- **Schwebende Navigation unten:** eine Pill-förmige, halbtransparente Leiste mit wenigen Icons,
  die über dem Inhalt schwebt, plus ein separater runder Button rechts daneben.
- **Schwebende „Läuft gerade“-Leiste** über der Navigation (im Original der Player).
  Für Gravity ✅: die laufende Trainingseinheit mit Timer, um jederzeit zurückzuspringen.
- Darunter horizontal scrollbare Bereiche mit großen quadratischen Karten (für Jahresrückblick / Highlights nutzbar).

### 3.2 Kachel-Dashboard (generelles Design)

<img src="design/references/02-kachel-dashboard.png" alt="Referenz 2" width="280">

**Das ist das bevorzugte Gesamtdesign (✅).**

- **Dunkles Theme** mit dunkelgrauem (nicht rein schwarzem) Hintergrund, Kacheln eine Stufe heller.
- **Abschnitte** mit Überschrift links und „Bearbeiten“ rechts (Kacheln je Abschnitt anpassbar).
- **2-spaltige Kacheln**, große Eckenradien, kein harter Rand.
- **Aufbau einer Kachel:**
  1. Titel + Pfeil (→) oben rechts für die Detailansicht
  2. Großer Wert (z. B. `1:09:50`, `46,4`, `33 bpm`)
  3. Untertitel oder farbige Bewertung (z. B. „Gut“, „Durchschnittlich“)
  4. **Mini-Chart** im unteren Bereich: Linie mit hervorgehobenem Endpunkt, Vergleichslinie (grau),
     Balken oder Fortschrittsbalken
- **Akzentfarben nach Bedeutung:** Türkis (Aktivität), Orange (Kraft, Werte), Blau/Grün/Gelb/Rot (Zonen).
- **Navigation unten:** runder Button links (Training starten), Eingabefeld-Pill in der Mitte, runder „+“-Button rechts.
  Für Gravity ✅: die **Schnellsuche** ist ein eigener runder Button in der Navigationsleiste, **unten rechts**.
- Kopfzeile mit Titel mittig und runden Icon-Buttons links (Kalender) und rechts (Mehr).

### 3.3 Muskelregeneration

<img src="design/references/03-muskelregeneration.png" alt="Referenz 3" width="280">

**Pflicht-Feature (✅).**

- Breite Kachel „Muskelregeneration“ mit 2-spaltiger Liste der Muskelgruppen.
- Pro Muskel: **kleine Körpergrafik**, in der der Muskel hervorgehoben ist, Name, „xx % erholt“
  und eine **Segmentanzeige** (10 Punkte), farbig nach Erholungsgrad.
- Detailansicht per Pfeil (→).
- Abschnitt „Krafttraining“ mit Kacheln für Gesamt-Sätze und Gesamtvolumen.

✅ **Berechnung:** aus Volumen, Intensität (RIR) und Zeit seit dem letzten Training je Muskel, mit primären und sekundären Muskeln je Übung (Details in `requirements.md`).

---

## 4. Design-System (abgeleitet)

| Element | Vorgabe |
|---|---|
| Theme | **Nur Dark Mode** (kein Hell-Modus) |
| Hintergrund | Dunkelgrau, Kacheln eine Stufe heller |
| Ecken | Groß (ca. 20–24 pt bei Kacheln, Pill-Form bei Buttons/Leisten) |
| Raster | 2 Spalten, breite Kacheln über volle Breite möglich |
| Typografie | SF Pro; großer fetter Seitentitel, große Zahlen in Kacheln |
| Navigation | Schwebende Pill-Leiste unten mit Material-/Blur-Effekt, separate runde Buttons |
| Diagramme | Swift Charts; Linie mit Endpunkt, Balken, Segmentanzeigen |
| Primärfarbe | **Rot, ca. `#FF3030`** (Standard-Akzent, in den Einstellungen änderbar) |
| Farben | Drei getrennte Gruppen: Aktion, Status, Datenkategorie (Details und Regeln: [design-system.md](design-system.md)) |

Offen ist nur noch das App-Icon (kein Blocker für die Umsetzung).

---

## 5. Features aus den Ideen (priorisiert von Jonathan, 03.12.2026)

### 5.1 Pflicht (✅)

| Feature | Beschreibung |
|---|---|
| Live Activity + Dynamic Island | Laufendes Training und Pausentimer auf dem Sperrbildschirm und in der Dynamic Island |
| Live-Workout-Ansicht | Eigene Ansicht für das laufende Training, Satz für Satz |
| „Letztes Mal“-Werte | Werte der letzten Einheit direkt neben jedem Satz anzeigen |
| Letzte Werte übernehmen | Mit einem Tipp die Werte vom letzten Mal (bzw. vom vorherigen Satz) übernehmen |
| Schnelle Eingabe statt Tippen | Gewicht und Wiederholungen schneller erfassen als per Zahlentastatur – **alle Ansätze kombiniert:** Stepper (+/− in sinnvollen Schritten, z. B. 2,5 kg), Wischen bzw. Scroll-Rad, vorgeschlagene Werte als Chips (letztes Mal, +2,5 kg, +1 Wdh.), Satz mit einem Tipp als „wie geplant erledigt“ abhaken, Platten-Eingabe. Jonathan prüft danach, ob es so passt. |
| Muskel-Heatmap | Körpermodell von vorne und hinten, eingefärbt nach Belastung bzw. Regeneration |
| Kalender-Heatmap | Trainingstage im Kalender-Raster mit Streaks |
| Gravity Wrapped | Jahresrückblick mit großen Karten im Stil von Referenz 1 |
| Platten-Ansicht und -Eingabe | Bei Langhantel (z. B. Bankdrücken) und Plate-loaded-Maschinen die Scheiben grafisch sehen und das Gewicht über die Scheiben eingeben bzw. tracken; passt zur „schnellen Eingabe“ |
| Plattenrechner | Zeigt, welche Scheiben pro Seite für ein Zielgewicht nötig sind (Stangengewicht und verfügbare Scheiben einstellbar) |
| Progressive-Overload-Vorschläge | Vorschlag für das nächste Gewicht bzw. die nächsten Wiederholungen auf Basis der letzten Einheiten (Doppelte Progression mit Wiederholungs-Zielbereich und RIR) |
| 1RM | Geschätztes 1RM pro Übung mit Verlauf (Epley-Formel) |
| Satztypen | Supersätze, Dropsets, Aufwärmsätze u. ä. |
| Körpermaße und Körper-Tracking | Körpermaße (Umfänge, KFA u. a.) zusätzlich zum Körpergewicht, mit Verlauf |
| Import | Import aus **Apple Health** (Hevy später, Bevel entfällt mangels Export) |
| Maschinen-Varianten | Dieselbe Übung an verschiedenen Geräten tracken (z. B. zwei Butterfly-Maschinen verschiedener Marken mit unterschiedlichen Gewichtsskalen). Beim Loggen wählt man das Gerät, das gerade frei ist; Verlauf und letzte Werte gelten pro Gerät. Idealerweise Umrechnung zwischen Geräten, damit Werte vergleichbar bleiben. |
| Trainingsnotizen | Notizen pro Übung (z. B. Sitzeinstellung, Technik-Hinweise), beim nächsten Mal sichtbar |
| Ersatzübung | Übung im laufenden Training per Tipp durch eine passende Alternative ersetzen |
| Volumen pro Muskelgruppe | Sätze bzw. Volumen pro Muskelgruppe und Woche; zeigt damit auch die Muskel-Balance (z. B. Push/Pull, Ober-/Unterkörper) |
| Trainingszeit-Statistik | Dauer der Trainings, Trainingszeiten und Verteilung über Woche und Tageszeit |
| Backup und Export | Eigene Sicherung und Export der Daten (z. B. CSV/JSON) |
| Gym-Check-in | Check-in beim Gym. **Kein automatischer Start per Standort**, weil das Gym im selben Gebäude wie ein Supermarkt liegt (zu viele Fehlauslöser). Stattdessen Erinnerung bzw. Hinweis in Gym-Nähe. Option: eigener NFC-Sticker im Gym, Kurzbefehle-Automation „NFC-Tag“ startet das Training. Die Mitgliedskarte (vermutlich RFID) lässt sich voraussichtlich nicht nutzen, daher NFC-Sticker als Lösung. Dafür bietet die App einen Kurzbefehl „Training starten“ (App Intent) an. |
| Spindnummer | Vor dem Training Spindnummer eintragen, während des Trainings sichtbar (z. B. in Live Activity und Workout-Ansicht) |
| Vorlagen aus Verlauf | Ein vergangenes Training als Vorlage speichern bzw. wiederholen |
| Smarte Satzpausen | Pausentimer passt sich an (z. B. länger bei schweren Grundübungen, kürzer bei Isolationsübungen bzw. Supersätzen) |
| Übungs-Detailseite | Pro Übung: Verlauf, Bestleistungen, 1RM, Notizen, Geräte-Varianten |
| Wochenrückblick | Überblick über die Trainingswoche (Einheiten, Volumen, Muskelgruppen, Zeit) |
| Unilateral-Tracking | **Sehr wichtig:** einseitige Übungen getrennt für links und rechts erfassen und auswerten |
| Haptisches Feedback | Vibration z. B. bei Pausenende, abgehaktem Satz und neuer Bestleistung |
| Mesozyklen | Trainingsblöcke über mehrere Wochen planen, inkl. Deload |
| „Gerät belegt“-Modus | Ist ein Gerät belegt, die Übungsreihenfolge im laufenden Training mit einem Tipp umstellen (Übung nach hinten schieben, nächste vorziehen) |
| Schmerz- und Verletzungsnotizen | Notizen zu Schmerzen oder Verletzungen, die bei den betroffenen Übungen angezeigt werden |
| Musiksteuerung (Spotify) | Spotify im Workout steuern, ohne die App zu wechseln (über das Spotify iOS SDK „App Remote“; setzt die installierte Spotify-App voraus) |
| Offline-first | **Sehr wichtig:** alles funktioniert ohne Netz, Sync läuft im Hintergrund nach |
| Kalibrierung | Bei neuen Übungen bzw. Geräten das passende Startgewicht ermitteln |
| Satz-Bewertung | Pro Satz optional mit einem Tipp bewerten, wie schwer er war (RIR), als Basis für Progressive-Overload-Vorschläge |
| Aufwärm-Rechner | Aufwärmsätze automatisch aus dem Arbeitsgewicht berechnen |
| Session-Score | Bewertung einer Einheit (z. B. aus Volumen, Leistung und Vergleich zu vorher) |
| Vergleich | Zwei Zeiträume oder Einheiten miteinander vergleichen |
| Trainingspartner-Modus | Eine zweite Wertereihe für den Trainingspartner im selben Training mitloggen |
| Bodyweight-Übungen mit Zusatzgewicht | **Wichtig:** z. B. Klimmzüge oder Dips mit Zusatzgewicht; Körpergewicht wird eingerechnet |
| Cardio-Geräte | Laufband, Crosstrainer, Rudergerät u. a. mit Dauer, Distanz, Steigung, Watt; Herzfrequenz aus Apple Health |
| Akzentfarbe | Wählbare Akzentfarbe in den Einstellungen (Dark Mode bleibt Standard) |
| Nachtragen | Trainings bzw. Sätze nachträglich mit Datum und Uhrzeit erfassen |
| Pausentimer im Hintergrund | **Sehr wichtig:** Timer läuft weiter, wenn die App im Hintergrund ist, mit Mitteilung bei Pausenende |
| Bestleistungs-Arten | Bestleistungen getrennt nach Gewicht, Wiederholungen, Volumen und 1RM |
| Suchfeld und Favoriten | **Wichtig:** Übungen schnell suchen und Favoriten markieren |
| Einheiten | kg/lbs und km/mi in den Einstellungen wählbar |
| Onboarding | Kurze Einrichtung beim ersten Start (z. B. Health-Zugriff, Einheiten, Körpergewicht) |
| Schnellsuche | Runder Such-Button in der Navigationsleiste, unten rechts |
| Deload-Hinweis | Hinweis, wenn eine Entlastungswoche sinnvoll wäre |
| Gym-Auslastung | Auslastung von der Website des Gyms abrufen; wenn das nicht (mehr) klappt, „nicht verfügbar“ anzeigen |

### 5.2 Später (⏳)

| Feature | Priorität | Beschreibung |
|---|---|---|
| Apple Watch | Gewünscht, spätere Version | Workout auf der Uhr mitloggen |
| PR-Feiern | Niedrig | Kurze Animation bei neuer Bestleistung |
| Widgets | Niedrig | Heutiges Training, Regeneration, Gewichtstrend |
| Große Übungsbibliothek | Später | Kuratierte Bibliothek mit vielen Übungen, Anleitungen und Muskelzuordnung. Eigene Übungen anlegen gehört trotzdem in Version 1. |
| Equipment-Profil | Später | Verfügbare Geräte und Scheiben je Studio hinterlegen |
| Ziele | Niedrig | Ziele (z. B. Gewicht oder Zielleistung) mit Fortschritt und Prognose |
| Ernährung | Später (nicht V1) | Erstmal nicht, später erweiterbar |
| Schlaf und HRV | Später (nicht V1) | Erstmal nicht, später erweiterbar |
| Technik-Videos | Später | Erstmal nicht |
| Tempo und Bewegungsumfang | Später | Erstmal nicht so wichtig |
| Trainings-Sharing | Später | Training als Bild teilen |
| Tagesform | Später | Erstmal nicht |
| Face ID | Später | Erstmal nicht nötig |
| Import aus Hevy | Später | CSV-Export von Hevy |
| Siri | Später | Sprachsteuerung erstmal nicht (der Kurzbefehl „Training starten“ für NFC kommt trotzdem in V1) |
| Fortschrittsfotos | Später | Erstmal nicht |

---

## 6. Entscheidungen zu den offenen Punkten (03.12.2026)

Alle offenen Punkte sind entschieden. Details stehen in [`requirements.md`](requirements.md).

| Punkt | Entscheidung |
|---|---|
| Auswertungen | Umfang wie beschrieben; Jonathan meldet Lücken |
| Schnelle Eingabe | Alle Ansätze kombinieren, danach prüfen |
| Progressive Overload / 1RM | Doppelte Progression mit RIR und Wdh.-Zielbereich; 1RM nach Epley |
| Import | V1 nur Apple Health; Hevy später; Bevel entfällt (kein Export) |
| Muskelregeneration | Wie vorgeschlagen (Volumen, RIR, Zeit, primäre/sekundäre Muskeln) |
| Tabs | Home, Training, Verlauf/Auswertungen, Körper; Suche als Button unten rechts |
| Farbe & Theme | Nur Dark Mode, Primärfarbe ca. `#FF3030` |
| Code-Qualität | **Sauber, modular, leicht erweiterbar** (siehe [`architecture.md`](architecture.md)) |
