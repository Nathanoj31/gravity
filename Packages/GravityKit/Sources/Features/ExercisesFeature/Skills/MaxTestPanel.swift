import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Max-Tests (CA-09): letzte Ergebnisse je Übung mit Verlauf, Erinnerungs-Abstand und Start.
struct MaxTestPanel: View {
    let report: MaxTestReport
    let canStart: Bool
    let onStart: @MainActor () -> Void

    @AppStorage(MaxTestReminder.intervalKey) private var intervalWeeks = MaxTestReminder.defaultIntervalWeeks

    var body: some View {
        GravityPanel(String(localized: "Max-Test"), icon: "stopwatch", footer: footer) {
            if report.entries.isEmpty {
                PanelNote(
                    text: String(localized: "Teste alle paar Wochen, wie viele saubere Wdh. bzw. wie lange Halten du schaffst."),
                    systemImage: "flag.checkered"
                )
            }
            ForEach(report.entries.prefix(6)) { entry in
                NavigationLink(value: ExerciseRoute.detail(entry.exerciseID)) {
                    PanelRow(entry.name, value: value(entry.latest?.value, kind: entry.kind), detail: history(entry))
                }
                .buttonStyle(.plain)
            }
            Menu {
                Picker("Erinnerung", selection: $intervalWeeks) {
                    ForEach(MaxTestReminder.options, id: \.self) { weeks in
                        Text(intervalText(weeks)).tag(weeks)
                    }
                }
            } label: {
                PanelRow(String(localized: "Erinnerung"), value: intervalText(intervalWeeks), systemImage: "bell.fill", color: GravityColor.warning)
            }
            PanelButtonRow(
                title: String(localized: "Max-Test starten"),
                subtitle: canStart ? startSubtitle : String(localized: "Erst das laufende Training beenden"),
                systemImage: "flag.checkered",
                tint: GravityColor.highlight
            ) {
                onStart()
            }
            .disabled(!canStart)
        }
    }

    private var footer: String? {
        guard let due = report.nextDue(intervalWeeks: intervalWeeks) else { return nil }
        return due <= .now
            ? String(localized: "Der nächste Test ist fällig.")
            : String(localized: "Nächster Test ab \(GravityFormat.day(due)).")
    }

    private var startSubtitle: String {
        String(localized: "Klimmzüge, Dips, Liegestütze und deine aktuellen Halte-Stufen")
    }

    /// „8 → 10 → 12“: die letzten Tests als kurzer Verlauf.
    private func history(_ entry: MaxTestReport.Entry) -> String? {
        guard entry.results.count > 1 else { return entry.latest.map { GravityFormat.day($0.date) } }
        return entry.results.suffix(4).map { value($0.value, kind: entry.kind) }.joined(separator: " → ")
    }

    private func value(_ value: Double?, kind: ExerciseKind) -> String {
        guard let value else { return "–" }
        return kind == .duration ? String(localized: "\(Int(value.rounded())) s") : String(localized: "\(Int(value.rounded())) Wdh.")
    }

    private func intervalText(_ weeks: Int) -> String {
        weeks == 0 ? String(localized: "Aus") : String(localized: "Alle \(weeks) Wochen")
    }
}
