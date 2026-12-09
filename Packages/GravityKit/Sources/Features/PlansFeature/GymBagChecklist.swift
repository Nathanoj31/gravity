import DesignSystem
import Domain
import SwiftUI

/// Gym-Tasche in der Karte „Als Nächstes“ (WO-32): Gegenstände für den nächsten Plan-Tag als Kapseln zum Abhaken.
///
/// Erscheint nur, wenn in den Einstellungen etwas eingetragen ist. Sobald alles gepackt ist, schrumpft sie auf eine
/// Zeile, damit die Karte ruhig bleibt; ein Tipp klappt sie wieder auf.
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
            if packed == items.count && !isExpanded {
                Button {
                    withAnimation(.snappy) { isExpanded = true }
                } label: {
                    Label("Tasche gepackt", systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.Status.success)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Packliste aufklappen")
            } else {
                VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                    Text("Gym-Tasche · \(packed) von \(items.count)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .monospacedDigit()
                    FlowLayout(spacing: GravitySpacing.xSmall) {
                        ForEach(items) { item in
                            chip(item, isPacked: bag.isPacked(item, on: now, calendar: calendar))
                        }
                    }
                }
            }
        }
    }

    private func chip(_ item: GymBag.Item, isPacked: Bool) -> some View {
        Button {
            var bag = GymBag(data: bagData)
            bag.togglePacked(item, on: .now, calendar: calendar)
            withAnimation(.snappy) {
                bagData = bag.data
                if !isPacked { isExpanded = false }
            }
        } label: {
            Label(item.name, systemImage: isPacked ? "checkmark.circle.fill" : "circle")
                .font(.footnote.weight(.semibold))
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
