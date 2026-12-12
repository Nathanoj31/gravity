import DesignSystem
import Domain
import Persistence
import SwiftUI

// MARK: - Kennzahlen und Mesozyklus im Kopf

/// Umfang des Plans als eine ruhige Textzeile (Variante 9A, 09.12.2026), z. B. „3 Tage · 14 Übungen · 48 Sätze“.
struct PlanStats: View {
    let days: [PlanDay]

    var body: some View {
        let entries = days.flatMap(\.orderedExercises)
        let sets = entries.reduce(0) { $0 + $1.workingSetCount }
        Text([
            GravityFormat.count(days.count, "Tag", "Tage"),
            GravityFormat.count(entries.count, "Übung", "Übungen"),
            GravityFormat.count(sets, "Satz", "Sätze"),
        ].joined(separator: " · "))
            .font(.gravity(.subheadline))
            .foregroundStyle(GravityColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                    Text(MesocycleProgress.label(weeks: weeks, index: currentIndex))
                        .font(.gravity(.title3, weight: .bold))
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
                .font(.gravity(.footnote))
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
                .font(.gravity(.caption, weight: .semibold))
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

extension PlanExercise {
    /// Kurzfassung der geplanten Sätze, z. B. „3 × 8–10 · 60 kg“ oder „4 × 10“; ohne Wdh.-Angabe „3 Sätze“.
    /// Für die Tageskarte im Plan-Detail und die eingeklappte Übungskarte im Builder.
    var setSummary: String {
        let working = orderedSets.filter { $0.type != .warmup }
        let count = working.count
        guard count > 0 else { return String(localized: "Noch keine Sätze") }
        var reps = Self.span(working.compactMap(\.targetReps))
        if let range = effectiveRepRange {
            reps = "\(range.lower)–\(range.upper)"
        }
        guard let reps else { return GravityFormat.count(count, "Satz", "Sätze") }
        var text = "\(count) × \(reps)"
        let weights = Set(working.compactMap(\.targetWeight))
        if weights.count == 1, let weight = weights.first, weight > 0 {
            text += " · \(GravityFormat.weight(weight))"
        }
        return text
    }

    private static func span(_ values: [Int]) -> String? {
        guard let low = values.min(), let high = values.max() else { return nil }
        return low == high ? "\(low)" : "\(low)–\(high)"
    }
}
