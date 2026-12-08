import SwiftUI

/// Grundgerüst einer Übersicht (Tab-Startseiten, Übungen, Skills): großer Titel, scrollender Inhalt
/// mit einheitlichen Rändern und optional ein Kopfbereich.
///
/// Standard ist der Sternenhimmel des Skill-Baums: der Kopfbereich steht direkt darauf. Mit `.plain`
/// bekommt der Kopf stattdessen die helle Fläche der Detailansichten, die ohne Kante in den Hintergrund übergeht.
public struct GravityScreen<Hero: View, Content: View>: View {
    private let title: String
    private let backdrop: ScreenBackdrop
    private let hero: Hero?
    private let content: Content

    public init(
        _ title: String,
        backdrop: ScreenBackdrop = .starField,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.backdrop = backdrop
        self.hero = hero()
        self.content = content()
    }

    private init(title: String, backdrop: ScreenBackdrop, content: Content) {
        self.title = title
        self.backdrop = backdrop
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
                    .padding(.bottom, backdrop == .starField ? GravitySpacing.large : GravitySpacing.xLarge)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        if backdrop == .plain { HeroBackground() }
                    }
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
        .screenBackground(backdrop)
        .navigationTitle(title)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

public extension GravityScreen where Hero == EmptyView {
    /// Bildschirm ohne Kopfbereich.
    init(_ title: String, backdrop: ScreenBackdrop = .starField, @ViewBuilder content: () -> Content) {
        self.init(title: title, backdrop: backdrop, content: content())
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
