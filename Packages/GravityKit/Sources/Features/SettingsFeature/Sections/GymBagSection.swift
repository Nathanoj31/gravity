import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// Packliste für die Gym-Tasche (WO-32). Jeder Gegenstand gilt immer oder nur an gewählten Plan-Tagen,
/// z. B. der Gürtel nur am Beintag. Die Liste erscheint im Training-Tab in der Karte „Als Nächstes“.
struct GymBagSection: View {
    @Query(GravityQueries.activePlans) private var plans: [Plan]
    @AppStorage(GymBag.storageKey) private var bagData = Data()
    @State private var newItem = ""

    private static let footer = String(localized: """
        Erscheint vor dem Training in der Karte „Als Nächstes“. Tippe auf einen Gegenstand, \
        um ihn nur an bestimmten Plan-Tagen zu zeigen.
        """)

    var body: some View {
        let bag = GymBag(data: bagData)
        GravityPanel(footer: Self.footer) {
            ForEach(bag.items) { item in
                itemRow(item)
            }
            PanelTextField("Neuer Gegenstand, z. B. Kopfhörer", text: $newItem)
                .submitLabel(.done)
                .onSubmit { add(newItem) }
            if !newItem.trimmingCharacters(in: .whitespaces).isEmpty {
                PanelAddRow(title: "Hinzufügen") { add(newItem) }
            }
        }
        let suggestions = GymBag.suggestions.filter { name in
            !bag.items.contains { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
        }
        if !suggestions.isEmpty {
            // Vorschläge als Chips (Variante 13A vom 09.12.2026).
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                SectionTitle("Vorschläge")
                FlowLayout(spacing: GravitySpacing.xSmall) {
                    ForEach(suggestions, id: \.self) { name in
                        Button {
                            add(name)
                        } label: {
                            Label(name, systemImage: "plus")
                                .font(.gravity(.subheadline, weight: .semibold))
                                .foregroundStyle(GravityColor.textPrimary)
                                .padding(.horizontal, GravitySpacing.small)
                                .frame(minHeight: 36)
                                .background(GravityColor.surface, in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func itemRow(_ item: GymBag.Item) -> some View {
        Menu {
            Toggle("Bei jedem Training", isOn: Binding { item.isAlwaysNeeded } set: { _ in
                update { $0.makeAlwaysNeeded(item) }
            })
            ForEach(plans) { plan in
                Section(plan.name) {
                    ForEach(plan.orderedDays) { day in
                        Toggle(day.name, isOn: Binding { item.planDayIDs.contains(day.id) } set: { _ in
                            update { $0.toggle(day.id, for: item) }
                        })
                    }
                }
            }
            Button("Entfernen", systemImage: "trash", role: .destructive) {
                update { $0.remove(item) }
            }
        } label: {
            PanelItem(item.name, subtitle: subtitle(for: item), systemImage: GymBagSymbol.systemImage(for: item.name), tint: GravityColor.cardio) {
                PanelChevron()
            }
        }
        .buttonStyle(.plain)
    }

    /// „Immer“ oder die Namen der Plan-Tage, z. B. „Beine, Pull“.
    private func subtitle(for item: GymBag.Item) -> String {
        guard !item.isAlwaysNeeded else { return String(localized: "Bei jedem Training") }
        let names = plans.flatMap(\.orderedDays).filter { item.planDayIDs.contains($0.id) }.map(\.name)
        return names.isEmpty ? String(localized: "Plan-Tag gelöscht") : names.joined(separator: ", ")
    }

    private func add(_ name: String) {
        update { $0.add(name) }
        newItem = ""
    }

    private func update(_ change: (inout GymBag) -> Void) {
        var bag = GymBag(data: bagData)
        change(&bag)
        withAnimation(.snappy) { bagData = bag.data }
    }
}
