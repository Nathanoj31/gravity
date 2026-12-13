import SwiftUI

/// Art der Tab-Leiste (Einstellungen › Darstellung › Tab-Leiste), Design-Runde 4 Bereich 13.
///
/// Testphase vom 13.12.2026: Jonathan probiert A, D und F aus und entscheidet danach.
/// Das App-Target liest den Wert und baut die passende Navigation (`RootView`).
public enum TabBarStyle: String, CaseIterable, Identifiable, Sendable {
    /// A: schwebende Glas-Leiste von iOS 26 mit Suche rechts (bisher).
    case glass
    /// D: nur Wörter, der aktive Bereich rot unterstrichen.
    case textTabs
    /// F: keine Leiste, Bereiche per Wischen wie Seiten, unten Punkte.
    case pages

    /// UserDefaults-Schlüssel der Einstellung (Standard: `glass`).
    public static let storageKey = "settings.tabBarStyle"

    public var id: String { rawValue }

    /// Name in den Einstellungen.
    public var title: String {
        switch self {
        case .glass: String(localized: "A · Glas-Leiste (bisher)")
        case .textTabs: String(localized: "D · Text-Reiter")
        case .pages: String(localized: "F · Seiten wischen")
        }
    }
}

/// Ein Bereich in einer eigenen Tab-Leiste.
public struct TabBarItem<Value: Hashable>: Identifiable {
    public let title: String
    public let systemImage: String
    public let value: Value

    public var id: Value { value }

    public init(_ title: String, systemImage: String, value: Value) {
        self.title = title
        self.systemImage = systemImage
        self.value = value
    }
}

/// Tab-Leiste D: Wörter nebeneinander, aktiver Bereich weiß mit rotem Unterstrich, Suche als Lupe rechts.
public struct TextTabBar<Value: Hashable>: View {
    private let items: [TabBarItem<Value>]
    private let search: Value
    @Binding private var selection: Value

    public init(items: [TabBarItem<Value>], search: Value, selection: Binding<Value>) {
        self.items = items
        self.search = search
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button {
                    select(item.value)
                } label: {
                    let isActive = item.value == selection
                    Text(item.title)
                        .font(.gravity(.subheadline, weight: isActive ? .bold : .medium))
                        .foregroundStyle(isActive ? GravityColor.textPrimary : GravityColor.textTertiary)
                        .padding(.bottom, 4)
                        .overlay(alignment: .bottom) {
                            Capsule()
                                .fill(isActive ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear))
                                .frame(height: 2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item.value == selection ? .isSelected : [])
            }
            Button {
                select(search)
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.gravity(.body, weight: .semibold))
                    .foregroundStyle(selection == search ? GravityColor.textPrimary : GravityColor.textTertiary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Suche")
        }
        .padding(.horizontal, GravitySpacing.xSmall)
        .padding(.top, 2)
        .gravityHaptic(.selection, trigger: selection)
        .background {
            GravityColor.background
                .overlay(alignment: .top) { GravityColor.gridLine.frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func select(_ value: Value) {
        guard value != selection else { return }
        selection = value
    }
}

/// Tab-Leiste F: nur Punkte (aktiver breit), darunter der Name des Bereichs. Gewechselt wird per Wischen,
/// ein Tipp auf einen Punkt springt direkt hin.
public struct PageDotsBar<Value: Hashable>: View {
    private let items: [TabBarItem<Value>]
    @Binding private var selection: Value

    public init(items: [TabBarItem<Value>], selection: Binding<Value>) {
        self.items = items
        _selection = selection
    }

    public var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                ForEach(items) { item in
                    let isActive = item.value == selection
                    Button {
                        withAnimation(.snappy) { selection = item.value }
                    } label: {
                        Capsule()
                            .fill(isActive ? GravityColor.textPrimary : GravityColor.textTertiary.opacity(0.6))
                            .frame(width: isActive ? 18 : 6, height: 6)
                            .padding(.vertical, 8)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(isActive ? .isSelected : [])
                }
            }
            if let current = items.first(where: { $0.value == selection }) {
                Text(current.title)
                    .font(.gravity(.caption2, weight: .medium))
                    .foregroundStyle(GravityColor.textTertiary)
                    .contentTransition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 2)
        .animation(.snappy, value: selection)
    }
}
