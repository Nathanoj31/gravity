import SwiftUI

/// Grundgerüst einer Übersicht (Tab-Startseiten, Übungen, Skills): großer Titel, scrollender Inhalt
/// mit einheitlichen Rändern und optional ein Kopfbereich.
///
/// Standard ist `.overview`: mit der Einstellung „Sternenhimmel“ der Hintergrund des Skill-Baums, der Kopfbereich
/// steht direkt darauf. Ohne Sterne bekommt der Kopf die helle Fläche der Detailansichten, die ohne Kante
/// in den Hintergrund übergeht (Look vor dem Skills-Look).
public struct GravityScreen<Hero: View, Content: View>: View {
    private let title: String
    private let backdrop: ScreenBackdrop
    private let hero: Hero?
    private let content: Content
    private let showsLargeTitle: Bool
    @Environment(\.showsStarField) private var showsStarField

    /// - Parameter showsLargeTitle: `false` blendet den großen Titel aus, wenn der Kopfbereich selbst
    ///   die Überschrift bringt (Home-Begrüßung, Runde 4 5B). Der Titel bleibt für „Zurück“ erhalten.
    public init(
        _ title: String,
        backdrop: ScreenBackdrop = .overview,
        showsLargeTitle: Bool = true,
        @ViewBuilder hero: () -> Hero,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.backdrop = backdrop
        self.showsLargeTitle = showsLargeTitle
        self.hero = hero()
        self.content = content()
    }

    private init(title: String, backdrop: ScreenBackdrop, content: Content) {
        self.title = title
        self.backdrop = backdrop
        showsLargeTitle = true
        hero = nil
        self.content = content
    }

    public var body: some View {
        let showsStars = backdrop.showsStars(setting: showsStarField)
        ScrollView {
            VStack(spacing: 0) {
                if let hero {
                    VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                        hero
                    }
                    .padding(.horizontal, GravitySpacing.screenHorizontal)
                    .padding(.top, GravitySpacing.xxSmall)
                    .padding(.bottom, showsStars ? GravitySpacing.large : GravitySpacing.xLarge)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        if !showsStars { HeroBackground() }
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
        .starFieldLook(backdrop == .starField)
        .screenBackground(backdrop)
        .navigationTitle(title)
        .modifier(HiddenTitleModifier(isActive: !showsLargeTitle))
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

/// Blendet den Titel in der Navigationsleiste aus, ohne ihn zu löschen (Zurück-Knopf der nächsten Seite).
private struct HiddenTitleModifier: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content
                .toolbarTitleDisplayMode(.inline)
                .toolbar(removing: .title)
        } else {
            content
        }
    }
}

public extension GravityScreen where Hero == EmptyView {
    /// Bildschirm ohne Kopfbereich.
    init(_ title: String, backdrop: ScreenBackdrop = .overview, @ViewBuilder content: () -> Content) {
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
