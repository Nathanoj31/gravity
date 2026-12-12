import DesignSystem
import Domain
import SwiftUI

/// Gym-Tasche in der Karte „Als Nächstes“ (WO-32): eine Zeile mit Stand, aufgeklappt Kapseln zum Abhaken.
///
/// Erscheint nur, wenn in den Einstellungen etwas eingetragen ist. Startet zugeklappt, damit die Karte ruhig bleibt.
/// Ein Tipp auf die Zeile klappt die Liste auf oder zu.
struct GymBagChecklist: View {
    /// Plan-Tag des nächsten Trainings; `nil` bei freiem Training (dann nur Gegenstände für „immer“).
    let planDayID: UUID?

    @AppStorage(GymBag.storageKey) private var bagData = Data()
    @State private var isExpanded = false

    private let calendar = Calendar(identifier: .gregorian)

    var body: some View {
        let bag = GymBag(data: bagData)
        let items = bag.items(for: planDayID)
        let now = Date.now
        let packed = items.count { bag.isPacked($0, on: now, calendar: calendar) }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                summaryRow(items: items, bag: bag, packed: packed, now: now)
                if isExpanded {
                    FlowLayout(spacing: GravitySpacing.xSmall) {
                        ForEach(items) { item in
                            chip(item, isPacked: bag.isPacked(item, on: now, calendar: calendar))
                        }
                    }
                    .transition(.opacity)
                }
            }
        }
    }

    /// Eine Zeile (Variante 3A, 09.12.2026): Titel, ein Punkt je Gegenstand und was noch fehlt. Tippen klappt die Liste auf.
    private func summaryRow(items: [GymBag.Item], bag: GymBag, packed: Int, now: Date) -> some View {
        let missing = items.filter { !bag.isPacked($0, on: now, calendar: calendar) }.map(\.name)
        return Button {
            withAnimation(.snappy) { isExpanded.toggle() }
        } label: {
            HStack(spacing: GravitySpacing.xSmall) {
                Text("Gym-Tasche")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                HStack(spacing: 4) {
                    ForEach(items) { item in
                        if bag.isPacked(item, on: now, calendar: calendar) {
                            Circle().fill(GravityColor.Status.success).frame(width: 7, height: 7)
                        } else {
                            Circle().strokeBorder(GravityColor.textTertiary, lineWidth: 1.5).frame(width: 7, height: 7)
                        }
                    }
                }
                Spacer(minLength: GravitySpacing.xSmall)
                Text(missing.isEmpty ? String(localized: "Alles gepackt") : String(localized: "Noch: \(missing.joined(separator: ", "))"))
                    .font(.gravity(.footnote))
                    .foregroundStyle(missing.isEmpty ? GravityColor.Status.success : GravityColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Image(systemName: "chevron.right")
                    .font(.gravity(.caption, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Gym-Tasche, \(packed) von \(items.count) gepackt")
        .accessibilityHint(isExpanded ? "Packliste zuklappen" : "Packliste aufklappen")
    }

    private func chip(_ item: GymBag.Item, isPacked: Bool) -> some View {
        Button {
            var bag = GymBag(data: bagData)
            bag.togglePacked(item, on: .now, calendar: calendar)
            withAnimation(.snappy) {
                bagData = bag.data
            }
        } label: {
            Label(item.name, systemImage: isPacked ? "checkmark.circle.fill" : "circle")
                .font(.gravity(.footnote, weight: .semibold))
                .foregroundStyle(isPacked ? GravityColor.Status.success : GravityColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, GravitySpacing.small)
                .padding(.vertical, 7)
                .background(GravityColor.surfaceElevated.opacity(isPacked ? 0.5 : 1), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isPacked ? "gepackt" : "offen")
    }
}
