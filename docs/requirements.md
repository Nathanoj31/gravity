# Gravity – Anforderungsdokument

> Stand: 03.12.2026 · Version 1.0 · Status: **Abgestimmt** (noch kein App-Code)
>
> Grundlage: [`design.md`](design.md) (Design und Feature-Entscheidungen).
> Umsetzung: [`architecture.md`](architecture.md) (Architektur und Meilensteine).

## Inhalt

1. [Ziel und Rahmen](#1-ziel-und-rahmen)
2. [Navigation und Bildschirme](#2-navigation-und-bildschirme)
3. [Funktionale Anforderungen](#3-funktionale-anforderungen)
4. [Berechnungen und Regeln](#4-berechnungen-und-regeln)
5. [Nicht-funktionale Anforderungen](#5-nicht-funktionale-anforderungen)
6. [Nicht in Version 1](#6-nicht-in-version-1)
7. [Technisch zu prüfen](#7-technisch-zu-prüfen)

**Prioritäten:** **P1** = Pflicht für Version 1 · **P1★** = von Jonathan als „wichtig“ oder „sehr wichtig“ markiert · **P2** = später.
Jede Anforderung hat eine ID (z. B. `WO-03`), damit Code, Issues und Tests darauf verweisen können.

---

## 1. Ziel und Rahmen

Gravity ist eine persönliche iPhone-App für Jonathan, die Krafttraining, Cardio und Körperdaten in einer App erfasst und auswertet. Sie soll die Features bekannter Gym-Apps vereinen.

| ID | Anforderung | Prio |
|---|---|---|
| RA-01 | Native iPhone-App mit SwiftUI, App-Sprache Deutsch | P1 |
| RA-02 | Einziger Nutzer ist Jonathan; kein Account, kein eigenes Backend | P1 |
| RA-03 | Version 1 fokussiert **nur aufs Gym** (Kraft, Cardio, Körper). Ernährung, Schlaf, HRV u. ä. sind ausgeschlossen, müssen aber später ergänzbar sein | P1 |
| RA-04 | Daten werden über iCloud zwischen Jonathans Geräten synchronisiert | P1 |
| RA-05 | Anbindung an Apple Health (lesen und schreiben) | P1 |
| RA-06 | Nur Dark Mode, Primärfarbe Rot (ca. `#FF3030`) | P1 |
| RA-07 | Code sauber, modular und leicht erweiterbar (siehe NF-Anforderungen und `architecture.md`) | P1★ |

---

## 2. Navigation und Bildschirme

### 2.1 Navigationsleiste

Schwebende, halbtransparente Pill-Leiste unten (siehe `design.md`, Referenz 1 und 2).

| ID | Anforderung | Prio |
|---|---|---|
| NAV-01 | Vier Tabs: **Home**, **Training**, **Verlauf** (inkl. Auswertungen), **Körper** | P1 |
| NAV-02 | Runder **Such-Button unten rechts** neben der Leiste öffnet die Schnellsuche (Übungen, Pläne, vergangene Trainings) | P1★ |
| NAV-03 | Läuft ein Training, schwebt darüber eine „Läuft gerade“-Leiste (Übung, Timer, Pause), Tipp öffnet die Live-Workout-Ansicht | P1 |
| NAV-04 | Einstellungen sind über einen runden Profil-/Mehr-Button oben rechts erreichbar | P1 |

### 2.2 Bildschirme

| Tab | Inhalt |
|---|---|
| **Home** | Großer Titel, Schnellzugriffs-Kacheln (2-spaltig: zuletzt genutzte Pläne, „Freies Training“, „Gewicht eintragen“, „Cardio starten“, Favoriten), darunter Kachel-Dashboard mit Mini-Charts in Abschnitten (Kraft, Cardio, Körper, Regeneration), Gym-Auslastung, Deload-Hinweis |
| **Training** | Pläne, Splits, Mesozyklen, Vorlagen; Training starten oder frei loggen; Übungsliste mit Suche und Favoriten |
| **Verlauf** | Kalender-Heatmap mit Streaks, Liste vergangener Trainings, Wochenrückblick, Auswertungen, Vergleich, Gravity Wrapped |
| **Körper** | Körpergewicht, Körpermaße, Muskelregeneration, Muskel-Heatmap, Schmerz- und Verletzungsnotizen |
| **Live-Workout** (Vollbild) | Laufendes Training Satz für Satz, Pausentimer, Spindnummer, Musiksteuerung |

---

## 3. Funktionale Anforderungen

### 3.1 Übungen (EX)

| ID | Anforderung | Prio |
|---|---|---|
| EX-01 | Eigene Übungen anlegen, bearbeiten, archivieren (Name, Kategorie, Equipment-Typ, primäre und sekundäre Muskeln) | P1 |
| EX-02 | Mitgelieferte Bibliothek mit rund 200 Übungen (Gym und Calisthenics) inkl. Muskeln und kurzen Technik-Hinweisen (`BuiltInExerciseCatalog`, `ExerciseGuide`, Panel „Technik“ in der Übungsansicht) | P1 |
| EX-03 | Übungstypen: Gewicht × Wdh., Körpergewicht, **Körpergewicht + Zusatzgewicht**, Körpergewicht mit Unterstützung, Zeit, Cardio (Dauer/Distanz/…) | P1★ |
| EX-04 | **Suchfeld und Favoriten** für Übungen, überall wo Übungen gewählt werden | P1★ |
| EX-05 | **Maschinen-Varianten:** pro Übung mehrere Geräte (z. B. zwei Butterfly-Maschinen verschiedener Marken). Verlauf, „letztes Mal“-Werte und Vorschläge gelten pro Gerät | P1 |
| EX-06 | Umrechnung zwischen Geräte-Varianten (Faktor und Versatz), optional per Vergleichssatz kalibrierbar, damit Verlauf und 1RM vergleichbar sind | P1 |
| EX-07 | Equipment-Angaben pro Übung/Gerät: Stangengewicht, Gewichtsschritte (z. B. 2,5 kg oder Steckgewicht 5 kg), plate-loaded ja/nein. **Gewichte je Gerät** (Schema V2): Steckgewicht von/bis mit Schritt und optionalem Zusatzgewicht, eigene Liste für unregelmäßige Stufen oder Leergewicht + Scheiben. Wischen, „+ Gewicht“, Dropsets und der Hinweis auf unpassende Gewichte nutzen nur diese Stufen | P1 |
| EX-08 | **Trainingsnotizen** pro Übung bzw. Gerät (z. B. Sitzeinstellung), werden beim nächsten Mal angezeigt | P1 |
| EX-09 | **Übungs-Detailseite:** Verlauf (Charts), Bestleistungen je Art, geschätztes 1RM, Notizen, Geräte-Varianten, letzte Einheiten | P1 |
| EX-10 | **Ersatzübungen:** pro Übung Alternativen hinterlegen; zusätzlich Vorschläge nach gleichen primären Muskeln | P1 |
| EX-11 | Unilaterale Übungen markieren (siehe WO-08) | P1★ |
| EX-12 | **Geräte-Einstellungen** je Gerät bzw. Übung als feste Felder (Name + Wert, z. B. „Sitz 4“, „Lehne 2“; Vorschläge Sitz, Lehne, Polster …). Erscheinen im Training an der Übung und in der Pause vor der Übung; im Training über „…“ › Geräte-Einstellungen änderbar (Schema V3) | P1 |
| EX-13 | **Angeheftete Notiz:** Im Training über „…“ › Notiz eine Erinnerung wie „Griff enger“ anheften (Standard). Sie steht bei jedem Training oben an der Übung, bis man sie mit dem Haken abhakt; dann wird sie gelöscht. Die angehefteten IDs liegen in `UserDefaults` (`PinnedNotes`), kein Schema-Wechsel | P1 |

### 3.2 Pläne, Splits und Mesozyklen (PL)

| ID | Anforderung | Prio |
|---|---|---|
| PL-01 | Trainingspläne anlegen: Trainingstage (z. B. Push/Pull/Beine) mit Übungen, Reihenfolge, Satzanzahl, Satztypen, Wdh.-Zielbereich, Ziel-RIR, Pausenzeit | P1 |
| PL-02 | Splits: Abfolge von Trainingstagen; die App schlägt den nächsten fälligen Tag vor (Tag nach dem zuletzt trainierten des zuletzt genutzten Plans, `UpNextPlanDay`). Home zeigt ihn als Karte „Heute: Pull“ mit Start-Knopf; heute schon trainiert = „Push erledigt“ und der nächste Tag leiser | P1 |
| PL-03 | **Mesozyklen:** Block über mehrere Wochen (z. B. 4–6) mit wöchentlicher Steigerung und optionaler Deload-Woche am Ende | P1 |
| PL-04 | **Vorlagen aus Verlauf:** ein vergangenes Training als Vorlage speichern oder direkt wiederholen | P1 |
| PL-05 | Supersätze und Zirkel im Plan festlegen (Übungen gruppieren) | P1 |

### 3.3 Live-Workout (WO)

| ID | Anforderung | Prio |
|---|---|---|
| WO-01 | Training starten aus Plan, aus Vorlage oder **frei** (leer, Übungen nach Bedarf hinzufügen) | P1 |
| WO-02 | Beim Start optional **Spindnummer** eintragen; sie ist während des Trainings in Workout-Ansicht, „Läuft gerade“-Leiste und Live Activity sichtbar | P1 |
| WO-03 | Sätze erfassen mit Gewicht, Wdh. und optional **RIR** (ein Tipp, 0–4+) | P1 |
| WO-04 | **Schnelle Eingabe** (alle Wege kombiniert): Stepper mit Gerätschritten, Scroll-Rad, Ziffernblock (WO-24), Vorschlags-Chips („wie letztes Mal“, „+2,5 kg“, „+1 Wdh.“, Overload-Vorschlag), Satz mit einem Tipp „wie geplant erledigt“ abhaken; Zahlentastatur bleibt als Fallback | P1 |
| WO-05 | **Platten-Eingabe** für Langhantel und plate-loaded Geräte: Scheiben pro Seite grafisch antippen, Gesamtgewicht wird berechnet; umgekehrt zeigt der **Plattenrechner** die Scheiben für ein Zielgewicht. Unter dem aktuellen Satz und in der Pause stehen die Scheiben je Seite als **Grafik** in Wettkampffarben | P1 |
| WO-06 | **„Letztes Mal“-Werte** neben jedem Satz (pro Gerät) und **Übernehmen per Tipp** (vom letzten Mal oder vom vorherigen Satz) | P1 |
| WO-07 | **Satztypen:** Arbeitssatz, Aufwärmsatz, Dropset, Supersatz, Satz bis Versagen; Aufwärmsätze zählen nicht ins Arbeitsvolumen | P1 |
| WO-08 | **Unilateral-Tracking:** bei einseitigen Übungen Werte getrennt für links und rechts; Auswertungen zeigen beide Seiten und den Unterschied. Im Training eine Zeile: ein Gewicht für beide Seiten, daneben Wdh. L und R; abgehakt zeigt eine Kapsel die schwächere Seite (ab 10 % in Amber). Verschiedene Gewichte bzw. Zeit-Übungen = zwei Zeilen. Übungsseite: Seitenvergleich der letzten Trainings (`SideDifference`) | P1★ |
| WO-09 | **Bodyweight + Zusatzgewicht:** das aktuelle Körpergewicht wird beim Satz gespeichert und für Volumen und 1RM eingerechnet | P1★ |
| WO-10 | **Cardio im Training:** Geräte wie Laufband, Crosstrainer, Rudergerät, Rad mit Dauer, Distanz, Steigung, Geschwindigkeit, Watt, Stufe; Herzfrequenz aus Apple Health | P1 |
| WO-11 | **Pausentimer** startet nach jedem abgehakten Satz automatisch; **läuft im Hintergrund weiter** und meldet das Ende per Mitteilung und Haptik. Die Pause zeigt, was als Nächstes kommt: Übung, Satz, Gewicht × Wdh., Geräte-Einstellungen (EX-12) und Scheiben | P1★ |
| WO-12 | **Smarte Satzpausen:** Standardpause hängt von Übung und Satztyp ab (z. B. schwere Grundübung 3 min, Isolation 90 s, im Supersatz keine Pause zwischen den Übungen); manuell ±15 s anpassbar. Nach schweren Sätzen (Grundübung bis 5 Wdh., RIR 0, Versagen) 30 s mehr, außer die Pause steht fest im Plan (`SetIntensity`) | P1 |
| WO-13 | **„Gerät belegt“:** aktuelle Übung mit einem Tipp nach hinten schieben, eine andere vorziehen („Jetzt machen“) oder tauschen; Reihenfolge per Drag & Drop änderbar (Karte zwischen zwei Übungen ziehen), Drag auf eine andere Karte verbindet beide zum Supersatz | P1 |
| WO-14 | **Ersatzübung im Training:** Übung per Tipp gegen eine Alternative tauschen (EX-10) | P1 |
| WO-15 | **Aufwärm-Rechner:** schlägt Aufwärmsätze aus dem geplanten Arbeitsgewicht vor (siehe 4.5) | P1 |
| WO-16 | **Kalibrierung:** bei neuer Übung bzw. neuem Gerät ohne Verlauf ein Startgewicht über kurze Test-Sätze ermitteln (siehe 4.6) | P1 |
| WO-17 | **Trainingspartner-Modus:** zweite Wertereihe pro Satz für einen Partner (Name frei); Partnerwerte fließen nicht in Jonathans Statistik, sind aber im Training gespeichert | P1 |
| WO-18 | Hinweise im Training: Trainingsnotiz der Übung, aktive Schmerznotiz (BO-06), Overload-Vorschlag (4.2). Gleiches Gewicht (eine Wdh. mehr, halten) steht als Platzhalter im Satz; ein neues Gewicht (rauf/runter) nur als Chip „Heute 82,5 kg?“ am ersten Arbeitssatz, Tipp übernimmt, langer Druck blendet aus | P1 |
| WO-19 | **Haptisches Feedback:** Satz abgehakt, Pausenende, neue Bestleistung, Training beendet | P1 |
| WO-20 | Training beenden: Zusammenfassung mit Dauer, Volumen, Bestleistungen, Session-Score; Speichern in Apple Health als Workout | P1 |
| WO-21 | **Nachtragen:** Training oder einzelne Sätze nachträglich mit Datum/Uhrzeit erfassen oder bearbeiten; beim Anlegen optional Übungen und Sätze eines Plan-Tags oder früheren Trainings übernehmen | P1 |
| WO-22 | Ein laufendes Training übersteht App-Beenden, Absturz und Neustart des iPhones ohne Datenverlust | P1★ |
| WO-23 | **Musiksteuerung (Spotify)** in der Workout-Ansicht: Titel anzeigen, Play/Pause, vor/zurück | P1 |
| WO-24 | **Satz-Eingabe per Ziffernblock** für den ganzen Satz (Gewicht → Weiter → Wdh. → Abhaken); Standard, alternativ Schnellknöpfe (WO-30). Wischen über den Wert wurde getestet und wieder entfernt (zu umständlich, Entscheidung 08.12.2026) | P1 |
| WO-25 | Nach dem Haken scrollt die Liste zum nächsten Satz, im Supersatz zur nächsten Übung der Gruppe | P1 |
| WO-26 | **Rückgängig** für Abhaken, Satz löschen und Übung entfernen (Leiste über der Satzleiste, 5 s) | P1 |
| WO-27 | **Hinweis auf unpassende Gewichte:** Ein Gewicht, das es am Gerät nicht gibt (EX-07), wird markiert, mit den nächsten Stufen zum Antippen | P1 |
| WO-28 | Langes Drücken auf den Haken: **Dropset anhängen** (ca. −20 %, auf echte Stufe gerundet) und **Teilwiederholungen** (+1 bis +5; zählen nicht ins Volumen/1RM) | P1 |
| WO-29 | **Echte Pausen:** Abstand zwischen zwei Haken minus geschätzter Satzdauer (3 s je Wdh.), Ø und längste Pause in Zusammenfassung und Trainingsdetail | P1 |
| WO-30 | **Schnellknöpfe** als zweite Satz-Eingabe (Einstellungen › Training › Satz-Eingabe: *Ziffernblock* oder *Schnellknöpfe*): unter dem aktuellen Satz „Wie angezeigt“, „+1 Wdh.“ und „+ Gewichtsschritt“; ein Tipp trägt ein und hakt ab. Tipp auf die Werte öffnet weiter den Ziffernblock | P1 |
| WO-31 | **Vergleich zum letzten Mal:** unter dem aktuellen Satz eine leise graue Zeile, z. B. „+2,5 kg zum letzten Mal“ (erst Last, bei gleicher Last Wdh., bei Zeit-Übungen Sekunden). Gleich wie letztes Mal = keine Zeile. Abschaltbar in Einstellungen › Training (`SetComparison`) | P2 |
| WO-32 | **Gym-Tasche:** Packliste in Einstellungen › Gym-Tasche; jeder Gegenstand gilt immer oder nur an gewählten Plan-Tagen. Erscheint als Kapseln zum Abhaken in der Karte „Als Nächstes“, abgehakt gilt nur für heute; alles gepackt = eine Zeile (`GymBag`) | P2 |

### 3.4 System-Integration (SY)

| ID | Anforderung | Prio |
|---|---|---|
| SY-01 | **Live Activity** auf dem Sperrbildschirm: aktuelle Übung, nächster Satz, Pausen-Countdown, Spindnummer | P1★ |
| SY-02 | **Dynamic Island:** kompakt Pausen-Countdown, erweitert wie SY-01 inkl. „Satz erledigt“- bzw. „Pause überspringen“-Button, dazu −1/+1 Wdh. für den nächsten Satz. Ein Tipp aktualisiert die Live Activity sofort (auch im Hintergrund), zum Pausenende erscheint der Haken wieder | P1★ |
| SY-03 | **Kurzbefehl „Training starten“** (App Intent, optional mit Plan/Split-Tag) – nutzbar für eine Kurzbefehle-Automation per NFC-Sticker im Gym | P1 |
| SY-04 | **Gym-Check-in-Erinnerung:** in der Nähe des Gyms eine Mitteilung „Training starten?“ – **kein automatischer Start** (Gym liegt im selben Gebäude wie ein Supermarkt). An-/abschaltbar, Gym-Standort in den Einstellungen | P1 |
| SY-05 | **Gym-Auslastung** (Fitness First Ettlingen) von der Website abrufen: aktuelle Auslastung in % als Kachel, dazu Tagesverlauf pro Stunde (vergangen, aktuell, voraussichtlich) für jeden Wochentag. Bei Fehler oder geändertem Format „nicht verfügbar“ anzeigen, ohne dass etwas anderes beeinträchtigt wird. Technik siehe Abschnitt 7 | P1 |
| SY-06 | **Homescreen-Widget** (klein und mittel): Serie, Wochenziel (Trainingstage, Wochenpunkte) und Gym-Auslastung (jetzt bzw. erwartet, mittel mit Tagesverlauf). Die App schreibt die Trainingstage per App Group (`GRAVITY_APP_GROUP`), das Widget rechnet Serie und Ziel selbst und lädt die Auslastung selbst. Kein Sperrbildschirm-Widget | P2 |

### 3.5 Körper (BO)

| ID | Anforderung | Prio |
|---|---|---|
| BO-01 | Körpergewicht erfassen, Trend (gleitender Durchschnitt) anzeigen; Abgleich mit Apple Health in beide Richtungen | P1 |
| BO-02 | **Körpermaße:** Umfänge (Brust, Taille, Hüfte, Arme L/R, Oberschenkel L/R, Waden L/R, Nacken, Schultern), Körperfettanteil; eigene Maße ergänzbar | P1 |
| BO-03 | **Muskelregeneration:** Ansicht wie Referenz 3 mit Körpergrafik, „xx % erholt“ und 10er-Segmentanzeige je Muskelgruppe (siehe 4.3) | P1 |
| BO-04 | **Muskel-Heatmap:** Körpermodell vorne und hinten, umschaltbar zwischen Regeneration und Belastung (Volumen im gewählten Zeitraum) | P1 |
| BO-05 | Muskelgruppen-Liste (mind.): Brust, vordere/seitliche/hintere Schulter, Lats, oberer Rücken/Trapez, unterer Rücken, Bizeps, Trizeps, Unterarme, Bauch, Quads, Beinbeuger, Gesäß, Waden, Adduktoren, Abduktoren | P1 |
| BO-06 | **Schmerz- und Verletzungsnotizen:** Datum, Körperstelle/Muskel, Stärke, Text, aktiv/abgeschlossen; aktive Notizen erscheinen bei betroffenen Übungen | P1 |

### 3.6 Auswertungen (AN)

Umfang wie hier beschrieben; Jonathan meldet, wenn etwas fehlt. Neue Auswertungen müssen sich als Kachel ergänzen lassen (siehe NF-07).

| ID | Anforderung | Prio |
|---|---|---|
| AN-01 | **Kachel-Dashboard** (Home) mit Mini-Charts, Abschnitte und Kacheln per „Bearbeiten“ ein-/ausblendbar und sortierbar | P1 |
| AN-02 | **Geschätztes 1RM** pro Übung mit Verlauf (Epley, siehe 4.1) | P1 |
| AN-03 | **Bestleistungs-Arten:** schwerstes Gewicht, meiste Wdh. (je Gewicht), bestes Satzvolumen, bestes Einheitsvolumen, bestes geschätztes 1RM | P1 |
| AN-04 | **Volumen pro Muskelgruppe** und Woche (Arbeitssätze und kg), primäre Muskeln voll, sekundäre halb; zeigt damit auch die **Muskel-Balance** (Push/Pull, Ober-/Unterkörper, links/rechts) | P1 |
| AN-05 | **Kalender-Heatmap** der Trainingstage mit aktuellem und längstem Streak (Streak in Wochen mit Ziel-Anzahl **Trainingstage**). Begriffe überall gleich: *Training* = eine Einheit, *Trainingstag* = Tag mit mindestens einem Training. Es zählen nur Gym-Trainings mit mindestens einem abgehakten Satz (`Workout.countsAsTraining`); leere, abgebrochene Trainings und Spaziergänge aus Health zählen nirgends. **Geplante Ruhetage** (Tipp auf einen Tag ohne Training in der Wochenleiste des Training-Tabs): Bleiben in einer Woche weniger freie Tage als das Wochenziel, sinkt das Ziel dieser Woche auf die freien Tage; eine ganze Woche Ruhe überbrückt die Serie (`PlannedRestDays`). | P1 |
| AN-06 | **Wochenrückblick:** Einheiten, Dauer, Volumen, Sätze je Muskelgruppe, Bestleistungen, Vergleich zur Vorwoche | P1 |
| AN-07 | **Trainingszeit-Statistik:** Dauer je Training, Summe je Woche/Monat, Verteilung über Wochentage und Tageszeit | P1 |
| AN-08 | **Session-Score** je Training (0–100, siehe 4.7) | P1 |
| AN-09 | **Vergleich:** zwei Zeiträume oder zwei Trainings nebeneinander (Volumen, Sätze, Bestleistungen, 1RM) | P1 |
| AN-10 | **Cardio-Auswertungen:** Dauer, Distanz, Energie, Herzfrequenz-Zonen (aus Health) | P1 |
| AN-11 | **Körper-Auswertungen:** Gewichtstrend, Körpermaße im Verlauf | P1 |
| AN-12 | **Gravity Wrapped:** Jahresrückblick als Karten-Story (Trainings, Stunden, Volumen, Top-Übungen, Bestleistungen, längster Streak, Lieblings-Trainingszeit) | P1 |
| AN-13 | **Deload-Hinweis** im Home-Dashboard (siehe 4.4) | P1 |
| AN-14 | **Herz & Fitness** (aus Health, wie Bevel): aktive Energie der Trainings und aktive Dauer als aufsummierte letzte 7 Tage (heute rechts) gegen die 7 Tage davor, VO₂max (Einstufung nach Alter/Geschlecht, ACSM-Richtwerte), Ruhepuls (30 Tage), Pulszonen 1–5 der Trainings (Anteil von HFmax = 208 − 0,7 × Alter). Dazu Gesamt-Sätze, Bestleistungen im Monat und Muskel-Balance Push/Pull/Beine (4 Wochen). Keine HRV; Ernährung und Schlaf siehe AN-18 | P1 |
| AN-18 | **Ernährung & Schlaf** (aus Health, nur lesen): Kachel „Ernährung“ (volle Breite) mit Protein und Kalorien von heute gegen Tagesziele (Standard 115 g / 2.700 kcal, Einstellungen › Apple Health), Marke bei 70 % des Protein-Ziels, Protein je kg Körpergewicht. Kacheln „Schlaf“ (Dauer letzte Nacht, 7 Nächte) und „Regelmäßigkeit“ (Standardabweichung von Einschlaf- und Aufwachzeit über 14 Nächte, Mittel beider; bis ±30 min regelmäßig, bis ±60 min mittel). Nacht = Schlafabschnitte von Mittag bis Mittag, Überlappungen einmal gezählt, Nickerchen (Beginn 11–18 Uhr) ausgenommen. Schlaf-Detailseite: Dauer je Nacht mit Trainingstagen, Schlaffenster der letzten 14 Nächte mit Volumen, Gym-Trainings nach ≥ 7 h gegen < 7 h Schlaf (je mind. 2), Schlafdauer/Einschlafzeit/Volumen auf einer Zeitachse. `HealthSyncManager.proteinToday()` + `NutritionGoals` für die 20-Uhr-Erinnerung | P1 |
| AN-17 | **Ziele mit Prognose:** Ziel je Übung als Gewicht für N Wdh. („100 kg Bank“, „Dips +40 kg“), Wdh. („20 Klimmzüge“) oder Haltezeit („Front Lever 10 s“). Wert je Training = bester sauberer Satz ohne Band/Hilfe, Gewicht per Epley auf die Ziel-Wdh. umgerechnet; erreicht erst mit echtem Satz. Prognose: Theil-Sen-Trend der letzten 120 Tage (mind. 3 Trainings über 10 Tage), grob angezeigt („In ca. 6 Wochen“, „Ca. Mitte März“), Stillstand und über 2 Jahre ohne Datum. Auf Home (3 offene), Training › Bibliothek › Ziele, Übungsseite. Speicherung als JSON in `UserDefaults` (`TrainingGoals`), im Backup enthalten, kein Schema-Wechsel | P1 |
| AN-15 | **Wochen-Rückblick als Story:** Mini-Wrapped je Kalenderwoche (Trainingstage und Wochenziel, Volumen gegen Vorwoche, Bestleistungen, Muskel und Übung der Woche, Cardio, Serie, Teilen-Karte). Karte auf Home sonntags und montags, Mitteilung sonntags 19 Uhr (abschaltbar), „Als Story ansehen“ im Wochenrückblick | P1 |
| AN-16 | **Abzeichen (Meilensteine):** ruhige Medaillen ohne Feier-Animation für Trainings (1–500), Serie (1–52 Wochen), Volumen (5/10/20 t in einer Woche, 100–1.000 t gesamt), Bestleistungen (1–100) und Skills (erste saubere Wdh. bzw. 3 s Halten der Ziel-Stufe, z. B. „Erster Muscle-up“; Anzahl Skill-Stufen; gemeisterte Skills). Jedes Abzeichen mit Datum, offene mit Fortschritt. Übersicht über die Home-Kachel „Abzeichen“, neue Abzeichen in der Zusammenfassung des Trainings. Skill-Abzeichen erst sichtbar, wenn der Skill begonnen ist. Katalog: `MilestoneCatalog` (IDs nie ändern) | P2 |
| AN-19 | **Kraft-Level:** Bei Grundübungen (Bank, Kniebeuge, Kreuzheben, Schulterdrücken, Rudern, Klimmzüge, Dips) ordnet die Übungsseite das beste geschätzte 1RM der letzten 90 Tage pro kg Körpergewicht ein: Einsteiger, Anfänger, Fortgeschritten, Stark, Elite (Skala mit Markierung, „noch +x kg bis …“). Richtwerte aus gängigen Kraftstandards (`StrengthLift`) | P1 |
| AN-20 | **Bereitschaft:** Ring auf Home (eigener Abschnitt oben) mit Tageswert aus Schlaf der letzten Nacht (30 %), HRV (SDNN der Apple Watch) gegen 28-Tage-Schnitt (30 %), Ruhepuls gegen 28-Tage-Schnitt (20 %) und Arbeitssätzen der letzten 7 Tage gegen den Wochenschnitt (20 %); fehlende Faktoren zählen anteilig nicht (`Readiness`) | P1 |
| AN-21 | **Relative Kraft:** geschätztes 1RM (bei Körpergewichtsübungen Gesamtlast) geteilt durch das Körpergewicht am Trainingstag, als Verlauf auf der Übungsseite und als Home-Kachel für die häufigste Grund- oder Körpergewichtsübung | P1 |
| AN-22 | **Monats-Wrapped:** dieselbe Story wie Gravity Wrapped für einen Kalendermonat (ohne Serien-Seite, Wochentage statt Monate). Karte auf Home am 1.–3., im Verlauf am 1.–7., jederzeit über ▶ am Monatsnamen im Verlauf | P1 |

### 3.7 Daten (DA)

| ID | Anforderung | Prio |
|---|---|---|
| DA-01 | **iCloud-Sync** aller Daten zwischen Jonathans Geräten (privat, ohne eigenes Backend) | P1 |
| DA-02 | **Apple Health schreiben:** Krafttraining- und Cardio-Workouts (Dauer, Energie), Körpergewicht, Körperfett, Taillenumfang | P1 |
| DA-03 | **Apple Health lesen:** Körpergewicht, Herzfrequenz während Trainings, aktive Energie, Cardio-Workouts anderer Apps | P1 |
| DA-06 | **Import aus Apple Health:** vergangene Workouts und Körpergewicht (einziger Import in V1) | P1 |
| DA-07 | Importe sind wiederholbar, ohne Duplikate zu erzeugen | P1 |
| DA-08 | **Backup und Export:** vollständiges Backup als JSON (wieder importierbar) und Export als CSV; manuell sowie automatisch täglich (14 bleiben), zusätzlich als Kopie in einem frei gewählten Ordner, z. B. iCloud Drive. Startet die Datenbank nicht, zeigt Gravity einen Rettungsbildschirm (erneut versuchen, Dateien teilen, mit letztem Backup neu starten) | P1★ |

### 3.8 Einstellungen und Onboarding (SE)

| ID | Anforderung | Prio |
|---|---|---|
| SE-01 | **Einheiten:** kg/lbs, km/mi | P1 |
| SE-02 | **Akzentfarbe** wählbar, Standard Rot `#FF3030` | P1 |
| SE-03 | Standard-Pausenzeiten, Gewichtsschritte, verfügbare Hantelscheiben und Stangen | P1 |
| SE-04 | Gym-Standort und Check-in-Erinnerung, Gym-Auslastung an/aus | P1 |
| SE-05 | Spotify verbinden/trennen | P1 |
| SE-06 | **Onboarding** beim ersten Start: Einheiten, Körpergewicht, Apple-Health-Zugriff, Mitteilungen, optional Import | P1 |

### 3.9 Calisthenics (CA)

Jonathan trainiert Gym und Calisthenics gemischt (Entscheidung 08.12.2026).

| ID | Anforderung | Prio |
|---|---|---|
| CA-01 | **Skill-Progressionen:** Skills mit Stufen (z. B. Tuck → Advanced Tuck → Straddle → Planche), je Stufe ein Ziel (z. B. 3 × 15 s). Gravity zeigt die aktuelle Stufe und wann die nächste dran ist | P1 |
| CA-02 | **Halte-Timer:** Bei Zeit-Übungen startet „Halten“ eine bildschirmfüllende Stoppuhr (3 s Countdown, Ring bis zur Zielzeit, Vibration beim Ziel). Ein Tipp stoppt, speichert die Zeit und hakt den Satz ab | P1 |
| CA-03 | **Gesamtlast:** Körpergewicht (aus Health bzw. Messwerten) + Zusatz − Unterstützung zählt bei allen Körpergewichtsübungen in Volumen, 1RM und Bestleistungen (Abschnitt 4.8) | P1 |
| CA-04 | **Band-Assistenz:** Band (Gelb, Rot, Schwarz, Lila, Grün, Blau) je Übung wählbar; die ungefähre Hilfe in kg zählt als Unterstützung | P1 |
| CA-05 | **Skill-Baum:** Übersicht aller Skills und freigeschalteten Stufen im Weltraum-Look | P1 |
| CA-06 | **Weste/Gürtel:** Einmal im Training anlegen (kg), gilt dann für alle offenen und folgenden Sätze von Körpergewichtsübungen; Ablegen per Kapsel im Trainingskopf | P1 |
| CA-07 | **Griff-Varianten** am Satz (Standard, eng, weit, Kammgriff, neutral, falscher Griff) statt eigener Übungen; je Übung wählbar, je Satz abweichend; Bestleistungen getrennt je Griff | P1 |
| CA-08 | **Wdh.-Qualität:** Satz als „mit Schwung/Kipping“ markieren (Langdruck auf den Haken). Zählt ins Volumen, aber nie als Bestleistung oder für eine Skill-Stufe | P1 |
| CA-09 | **Max-Test-Tage:** Erinnerung alle paar Wochen an einen Test (max. Wdh., längster Hold) mit Verlauf | P1 |
| CA-10 | **EMOM/AMRAP-Timer** für Zirkel im Training | P1 |
| CA-11 | **GtG mit einem Tipp:** „+1 Satz“ über Homescreen-Widget, Live Activity, Watch und Home-Kachel; Tageszähler „3/5 Sätze“ mit einstellbarer Übung, Satzzahl und Wdh. (Einstellungen › GtG). Jeder Tipp ist ein echter Satz; alle Sätze eines Tages bilden ein GtG-Training (`TrainingKind.gtg`). Design: Variante D „Großer Zähler“ (Wahl 10.12.2026), Widgets in allen vier Varianten zur Auswahl | P1 |

---

## 4. Berechnungen und Regeln

Alle Formeln liegen in eigenen, getesteten Modulen und sind über Parameter anpassbar (siehe `architecture.md`). Die Startwerte sind bewusst einfach und werden mit echten Daten nachjustiert.

### 4.1 Geschätztes 1RM (Epley)

`1RM = Gewicht × (1 + Wdh. / 30)` · bei 1 Wdh. gilt `1RM = Gewicht`.
Nur Arbeitssätze mit 1–12 Wdh. Bei Bodyweight-Übungen zählt `Körpergewicht + Zusatzgewicht`. Bei Geräte-Varianten wird über die Umrechnung (EX-06) normiert.

### 4.2 Progressive-Overload-Vorschlag (Doppelte Progression mit RIR)

Pro Übung im Plan: Wdh.-Zielbereich (z. B. 8–12) und Ziel-RIR (z. B. 1–2). Grundlage ist die letzte Einheit auf **demselben Gerät**:

1. Alle Arbeitssätze am oberen Ende des Bereichs **und** RIR ≥ Ziel → **Gewicht um einen Schritt erhöhen** (Gerätschritt, z. B. 2,5 kg) und Wdh. zurück auf das untere Ende.
2. Im Bereich → **gleiches Gewicht, +1 Wdh.** in mindestens einem Satz.
3. Unter dem Bereich oder RIR 0 mit Wdh.-Abfall → **Gewicht halten**; nach zwei Einheiten in Folge **einen Schritt reduzieren**.
4. Ohne RIR-Angabe wird nur nach Wdh. entschieden.

### 4.3 Muskelregeneration

Für jede Muskelgruppe wird eine Ermüdung aus den Arbeitssätzen der letzten Tage berechnet:

- Belastung je Satz = `1,0` (primärer Muskel) bzw. `0,5` (sekundärer Muskel) × Intensitätsfaktor (RIR 0: 1,2 · RIR 1–2: 1,0 · RIR 3+: 0,7 · ohne RIR: 1,0).
- Ermüdung baut sich über die Zeit ab; die Basis-Erholungszeit hängt von der Muskelgröße ab (z. B. kleine Muskeln 48 h, große 72 h) und wächst mit der Satzzahl.
- Anzeige: `% erholt` (0–100), gerundet auf die 10er-Segmentanzeige; Farbe von Rot (frisch belastet) über Gelb bis Grün (erholt).

### 4.4 Deload-Hinweis

Hinweis erscheint, wenn mindestens eines zutrifft:
- Das geschätzte 1RM stagniert oder sinkt bei mehreren Hauptübungen über 3 Einheiten.
- Die RIR-Werte liegen über eine Woche deutlich unter dem Ziel.
- Ein Mesozyklus erreicht seine geplante Deload-Woche.

Ein Hinweis ist nur ein Vorschlag; er lässt sich ausblenden.

### 4.5 Aufwärm-Rechner

Höchstens zwei Aufwärmsätze (Jonathans Wunsch, 08.12.2026): Grundübungen 50 % × 8 und 75 % × 4, Isolationsübungen 60 % × 8, gerundet auf verfügbare Scheiben bzw. den Gerätschritt. Im Live-Training legt Gravity sie automatisch vor der ersten Übung je Muskel an (abschaltbar in den Einstellungen). Nicht gemachte Aufwärmsätze werden beim Beenden entfernt.

### 4.6 Kalibrierung

Für neue Übungen bzw. Geräte: mit leichtem Gewicht starten, nach jedem Test-Satz (Ziel 8–10 Wdh.) RIR angeben; die App schlägt das nächste Gewicht vor, bis RIR 2–3 erreicht ist. Ergebnis wird Startgewicht. Ist eine andere Variante derselben Übung bekannt, wird ein Startwert über die Umrechnung vorgeschlagen.

### 4.7 Session-Score

0–100 aus (neu seit 14.12.2026, damit das erste Training nicht bestraft wird):

- **Fortschritt je Übung (50 %):** jede Übung gegen ihre letzte Einheit. Besser (höheres geschätztes 1RM bzw. längeres Halten oder mehr Wdh., oder gleiche Spitze mit mehr Volumen) = 1, gleich = 0,8, schwächer = 0,6. Eine neue Übung zählt wie „gleich“. Bestleistungen stecken im „besser“.
- **Erfüllte Plan-Sätze (35 %):** je Plan-Übung höchstens so viele Sätze wie geplant; Sätze von Übungen außerhalb des Plans (Ersatz) füllen fehlende auf.
- **Konstanz im Soll (15 %):** Trainingstage der Woche gegen die bis zum Wochentag fälligen (`Wochenziel × Tag / 7`, mindestens 1).

Fehlt ein Bestandteil (freies Training ohne Plan), verteilt sich sein Gewicht auf die übrigen. Gewichtung anpassbar.

### 4.8 Bodyweight-Volumen

`Volumen = (Körpergewicht + Zusatzgewicht − Unterstützung) × Wdh.` Das Körpergewicht wird beim Satz gespeichert (letzter Wert vor dem Training). Gilt für alle Körpergewichtsübungen, auch reine Bodyweight-Übungen mit Weste (Zusatz) oder Band (Unterstützung) (CA-03).

---

## 5. Nicht-funktionale Anforderungen

| ID | Anforderung | Prio |
|---|---|---|
| NF-01 | **Offline-first:** jede Funktion außer Gym-Auslastung, Spotify und Sync funktioniert ohne Netz; Daten werden immer zuerst lokal gespeichert, Sync läuft nach | P1★ |
| NF-02 | **Keine Datenverluste:** jeder abgehakte Satz ist sofort gespeichert (WO-22) | P1★ |
| NF-03 | **Schnelligkeit im Training:** Satz abhaken in einem Tipp, Eingabe ohne Tastatur möglich, App-Start in die laufende Session < 1 s | P1 |
| NF-04 | **Datenschutz:** keine Analyse- oder Tracking-Dienste, keine Daten an Dritte außer Apple (iCloud/Health) und Spotify (nur für die Musiksteuerung) | P1 |
| NF-05 | **Modularität:** Features als getrennte Module mit klaren Abhängigkeiten; Logik ohne UI-Abhängigkeit testbar | P1★ |
| NF-06 | **Testbarkeit:** alle Berechnungen (Abschnitt 4), Importe und Migrationen mit Unit-Tests | P1★ |
| NF-07 | **Erweiterbarkeit:** neue Auswertungs-Kacheln, Importer, Übungstypen und spätere Bereiche (Ernährung, Schlaf, Watch) lassen sich ergänzen, ohne bestehende Module umzubauen | P1★ |
| NF-08 | **Robuste Fremdquellen:** fällt Gym-Website, Spotify oder Health aus, zeigt nur die betroffene Funktion einen Hinweis | P1 |
| NF-09 | Datenmodell ist von Anfang an versioniert, damit spätere Änderungen ohne Datenverlust migrieren | P1 |
| NF-10 | Barrierearm: Dynamic Type in Listen und Einstellungen, VoiceOver-Labels für Buttons | P1 |

---

## 6. Nicht in Version 1

| Feature | Status |
|---|---|
| Apple Watch App | Gewünscht, nächste Version |
| PR-Feier-Animation | Später (haptisches Feedback bei Bestleistung ist in V1) |
| Widgets (Home-Bildschirm) | Homescreen-Widget umgesetzt (SY-06); Sperrbildschirm-Widget bewusst nicht |
| Große kuratierte Übungsbibliothek | Später |
| Equipment-Profil je Studio | Später |
| Ziele mit Prognose | Umgesetzt (AN-17) |
| Ernährung, Schlaf, HRV, Tagesform | Später |
| Technik-Videos, Tempo/Bewegungsumfang | Später |
| Trainings-Sharing als Bild | Später |
| Siri-Sprachsteuerung | Später (App Intent „Training starten“ ist in V1) |
| Import aus Hevy (CSV) | Später |
| Import aus Bevel | Entfällt (Bevel bietet keinen Export; Bevel-Workouts kommen ggf. über Apple Health) |
| Fortschrittsfotos, Face ID | Später |

---

## 7. Technisch zu prüfen

| Thema | Was zu prüfen ist |
|---|---|
| Gym-Auslastung | **Geprüft (03.12.2026):** Die Clubseite lädt die Daten als JSON von `https://www.fitnessfirst.de/club/api/usage/week/1890994800` (Club-ID Ettlingen). Antwort: pro Wochentag (`mon` … `sun`) Öffnungszeit und stündliche Einträge mit `startTime`, `endTime`, `percentage`, `level` (gesehen: `LOW`, `NORMAL`), `isCurrent`, `isFuture`. Die aktuelle Auslastung ist der Eintrag mit `isCurrent: true`. Inoffizielle Schnittstelle ohne Zusage, kann sich jederzeit ändern; daher eigenes, austauschbares Modul, Club-ID in den Einstellungen, Abruf nur bei Bedarf und höchstens alle paar Minuten |
| Spotify | Spotify iOS SDK („App Remote“): Registrierung einer App im Spotify-Developer-Dashboard, setzt die installierte Spotify-App voraus |
| App-Icon | Noch offen, kein Blocker |
