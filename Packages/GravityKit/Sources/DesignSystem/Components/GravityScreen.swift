import SwiftUI

/// Grundgerüst eines Tab-Bildschirms: großer Titel, dunkler Hintergrund, scrollender Inhalt
/// mit einheitlichen Rändern. Optional mit hellem Kopfbereich wie bei den Detailansichten,
/// der ohne Kante in den Hintergrund übergeht.
public struct GravityScreen<Hero: View, Content: View>: View {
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
                    .padding(.top, GravitySpacing.xxSmall)
                    .padding(.bottom, GravitySpacing.xLarge)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { HeroBackground() }
                }

                VStack(alignment: .leading, spacing: GravitySpacing.large) {
                    content
                }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xLarge)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .scrollIndicators(.hidden)
        .floatingControlsInset()
        .background(GravityColor.background)
        .navigationTitle(title)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

public extension GravityScreen where Hero == EmptyView {
    /// Bildschirm ohne Kopfbereich.
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, content: content())
    }
}

public extension View {
    /// Setzt das Gravity-Theme: Dark Mode und Akzentfarbe (RA-06, SE-02).
    func gravityTheme(accent: Color = GravityColor.accent) -> some View {
        self
            .preferredColorScheme(.dark)
            .tint(accent)
    }
}
