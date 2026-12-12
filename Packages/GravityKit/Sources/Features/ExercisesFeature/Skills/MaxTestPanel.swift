import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Max-Tests (CA-09) als Kacheln mit Fälligkeit (Variante 20A, 09.12.2026): letzter Wert je Übung,
/// oben rechts wann der nächste Test fällig ist (antippen ändert die Erinnerung), darunter ein leiser Start-Knopf.
struct MaxTestPanel: View {
    let report: MaxTestReport
    let canStart: Bool
    let onStart: @MainActor () -> Void

    @AppStorage(MaxTestReminder.intervalKey) private var intervalWeeks = MaxTestReminder.defaultIntervalWeeks

    private let columns = Array(repeating: GridItem(.flexible(), spacing: GravitySpacing.xSmall), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Text("Max-Test")
                    .font(GravityFont.sectionTitle)
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer(minLength: GravitySpacing.small)
                reminderMenu
            }
            if report.entries.isEmpty {
                PanelNote(
                    text: String(localized: "Teste alle paar Wochen, wie viele saubere Wdh. bzw. wie lange Halten du schaffst."),
                    systemImage: "flag.checkered"
                )
            } else {
                LazyVGrid(columns: columns, spacing: GravitySpacing.xSmall) {
                    ForEach(report.entries.prefix(6)) { entry in
                        NavigationLink(value: ExerciseRoute.detail(entry.exerciseID)) {
                            tile(entry)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button(action: onStart) {
                Text(canStart ? String(localized: "Max-Test starten") : String(localized: "Erst das laufende Training beenden"))
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .overlay(Capsule().strokeBorder(GravityColor.textPrimary.opacity(0.14), lineWidth: 1.5))
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(!canStart)
            .accessibilityHint(startSubtitle)
        }
    }

    private func tile(_ entry: MaxTestReport.Entry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.name)
                .font(.gravity(.caption))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value(entry.latest?.value, kind: entry.kind))
                .font(.gravity(.headline))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
            if let history = history(entry) {
                Text(history)
                    .font(.gravity(.caption2))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.small)
        .panelSurface()
        .accessibilityElement(children: .combine)
    }

    private var reminderMenu: some View {
        Menu {
            Picker("Erinnerung", selection: $intervalWeeks) {
                ForEach(MaxTestReminder.options, id: \.self) { weeks in
                    Text(intervalText(weeks)).tag(weeks)
                }
            }
        } label: {
            Text(dueText)
                .font(.gravity(.footnote, weight: .semibold))
                .foregroundStyle(isDue ? GravityColor.Status.warning : GravityColor.textSecondary)
                .contentShape(.rect)
        }
        .accessibilityHint("Erinnerung ändern")
    }

    private var isDue: Bool {
        guard let due = report.nextDue(intervalWeeks: intervalWeeks) else { return false }
        return due <= .now
    }

    private var dueText: String {
        guard intervalWeeks > 0 else { return String(localized: "Erinnerung aus") }
        guard let due = report.nextDue(intervalWeeks: intervalWeeks) else { return intervalText(intervalWeeks) }
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: .now), to: calendar.startOfDay(for: due)).day ?? 0
        switch days {
        case ...0: return String(localized: "Jetzt fällig")
        case 1..<14: return String(localized: "fällig in \(GravityFormat.count(days, "Tag", "Tagen"))")
        default: return String(localized: "fällig in \(GravityFormat.count(days / 7, "Woche", "Wochen"))")
        }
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
