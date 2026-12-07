import DesignSystem
import Persistence
import SwiftUI

// MARK: - Kennzahlen und Mesozyklus im Kopf

/// Umfang des Plans als drei beschriftete Kennzahlen in einem Panel.
struct PlanStats: View {
    let days: [PlanDay]

    var body: some View {
        let entries = days.flatMap(\.orderedExercises)
        let sets = entries.reduce(0) { $0 + $1.workingSetCount }
        HStack(spacing: 0) {
            stat(String(localized: "Trainingstage"), value: days.count)
            divider
            stat(String(localized: "Übungen"), value: entries.count)
            divider
            stat(String(localized: "Sätze"), value: sets)
        }
        .padding(.vertical, GravitySpacing.small)
        .panelSurface()
    }

    private var divider: some View {
        Rectangle()
            .fill(GravityColor.hairline)
            .frame(width: 1, height: 36)
    }

    private func stat(_ title: String, value: Int) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Aktuelle Woche im Mesozyklus mit Fortschritt; Pfeile wechseln die Woche, z. B. nach einer Pause
/// (verschiebt den Start), das Menü beendet den Block (PL-03).
struct MesocycleWeekCard: View {
    let mesocycle: Mesocycle
    let currentIndex: Int
    let onSelectWeek: @MainActor (Int) -> Void
    let onEnd: @MainActor () -> Void

    @State private var isConfirmingEnd = false

    var body: some View {
        let weeks = mesocycle.orderedWeeks
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .center, spacing: GravitySpacing.xSmall) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mesozyklus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                    Text(MesocycleProgress.label(weeks: weeks, index: currentIndex))
                        .font(.title3.bold())
                        .foregroundStyle(GravityColor.textPrimary)
                }
                Spacer(minLength: 0)
                RoundIconButton(String(localized: "Vorige Woche"), systemImage: "chevron.left") {
                    onSelectWeek(currentIndex - 1)
                }
                .disabled(currentIndex == 0)
                RoundIconButton(String(localized: "Nächste Woche"), systemImage: "chevron.right") {
                    onSelectWeek(currentIndex + 1)
                }
                .disabled(currentIndex + 1 >= weeks.count)
                Menu {
                    Button("Mesozyklus beenden", systemImage: "stop.circle", role: .destructive) { isConfirmingEnd = true }
                } label: {
                    RoundIconLabel(systemImage: "ellipsis")
                }
                .accessibilityLabel("Mesozyklus-Aktionen")
            }
            MesocycleProgress(mesocycle: mesocycle, currentIndex: currentIndex, showsLabel: false)
            Text(detail(weeks: weeks))
                .font(.footnote)
                .foregroundStyle(GravityColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .confirmationDialog("Mesozyklus beenden?", isPresented: $isConfirmingEnd, titleVisibility: .visible) {
            Button("Beenden", role: .destructive, action: onEnd)
        } message: {
            Text("Der Plan bleibt erhalten; Gravity plant danach ohne Wochensteigerung.")
        }
    }

    private func detail(weeks: [MesocycleWeek]) -> String {
        var parts: [String] = []
        if weeks.indices.contains(currentIndex), weeks[currentIndex].isDeload {
            parts.append(String(localized: "Diese Woche leichter trainieren."))
        } else if let percent = mesocycle.plannedIncreasePercent(inWeek: currentIndex), percent > 0 {
            parts.append(String(localized: "+\(GravityFormat.number(percent)) % gegenüber Woche 1."))
        }
        if let deload = weeks.firstIndex(where: \.isDeload), deload > currentIndex {
            parts.append(String(localized: "Deload in Woche \(deload + 1)."))
        }
        parts.append(String(localized: "Mit den Pfeilen wechselst du die Woche, z. B. nach einer Pause."))
        return parts.joined(separator: " ")
    }
}

// MARK: - Supersätze

/// Aufeinanderfolgende Übungen eines Tages; mehrere mit gleicher Supersatz-Nummer bilden einen Block.
struct SupersetBlock: Identifiable {
    let entries: [PlanExercise]

    var id: UUID { entries.first?.id ?? UUID() }
    var isSuperset: Bool { entries.count > 1 }

    /// Fasst benachbarte Übungen mit gleicher Supersatz-Nummer zusammen (PL-05).
    static func blocks(_ entries: [PlanExercise]) -> [SupersetBlock] {
        var result: [[PlanExercise]] = []
        for entry in entries {
            if let group = entry.supersetGroup, let last = result.last?.last, last.supersetGroup == group {
                result[result.count - 1].append(entry)
            } else {
                result.append([entry])
            }
        }
        return result.map { SupersetBlock(entries: $0) }
    }
}

/// Supersatz in der Tageskarte: Überschrift mit Erklärung und eine Klammer links neben den Übungen.
struct SupersetBlockView: View {
    let block: SupersetBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("Supersatz · im Wechsel, Pause erst danach", systemImage: "arrow.triangle.2.circlepath")
                .font(.caption.weight(.semibold))
                .foregroundStyle(GravityColor.Data.strength)
                .padding(.leading, GravitySpacing.small)
            HStack(spacing: GravitySpacing.xSmall) {
                Capsule()
                    .fill(GravityColor.Data.strength)
                    .frame(width: 3)
                VStack(spacing: 0) {
                    ForEach(block.entries) { ExercisePreviewRow(entry: $0) }
                }
            }
        }
        .padding(.vertical, GravitySpacing.xxSmall)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Supersatz")
    }
}
