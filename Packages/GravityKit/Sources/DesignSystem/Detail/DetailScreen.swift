import SwiftUI

/// Grundgerüst einer Detailansicht: oben ein heller Kopfbereich (Wert, Diagramm, Zeitraum),
/// der ohne Kante in den dunklen Seitenhintergrund übergeht, darunter Panels.
///
/// Beide Bereiche sind seitlich eingerückt; Elemente bis an den Rand (z. B. `MetricStrip`)
/// gleichen das mit `fullBleed()` aus.
public struct DetailScreen<Hero: View, Content: View>: View {
    private let title: String
    private let hero: Hero?
    private let content: Content

    public init(_ title: String, @ViewBuilder hero: () -> Hero, @ViewBuilder content: () -> Content) {
        self.title = title
        self.hero = hero()
        self.content = content()
    }

    private init(title: String, content: Content) {
        self.title = title
        hero = nil
        self.content = content
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let hero {
                    VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                        hero
                    }
                    .padding(.horizontal, GravitySpacing.screenHorizontal)
                    .padding(.top, GravitySpacing.xSmall)
                    .padding(.bottom, GravitySpacing.xLarge)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { HeroBackground() }
                }

                VStack(alignment: .leading, spacing: GravitySpacing.large) {
                    content
                }
                .padding(.top, hero == nil ? GravitySpacing.xSmall : 0)
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xLarge)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .scrollIndicators(.hidden)
        .floatingControlsInset()
        .background(GravityColor.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

public extension DetailScreen where Hero == EmptyView {
    /// Detailansicht ohne Kopfbereich, nur mit Panels.
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, content: content())
    }
}

/// Hintergrund des Kopfbereichs: oben einfarbig (auch beim Überziehen nach unten), unten weich ausgeblendet.
public struct HeroBackground: View {
    public init() {}

    public var body: some View {
        LinearGradient(
            stops: [
                .init(color: GravityColor.hero, location: 0),
                .init(color: GravityColor.hero, location: 0.72),
                .init(color: GravityColor.background, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(alignment: .top) {
            GravityColor.hero
                .frame(height: 1_000)
                .offset(y: -1_000)
        }
    }
}

public extension View {
    /// Hebt den seitlichen Rand einer Detailansicht auf, damit der Inhalt bis an den Bildschirmrand läuft.
    func fullBleed() -> some View {
        padding(.horizontal, -GravitySpacing.screenHorizontal)
    }
}
