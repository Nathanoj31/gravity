import SwiftUI

/// Story aus Vollbild-Farbseiten, vertikal zum Durchwischen (Gravity Wrapped, Wochen-Rückblick).
///
/// Kümmert sich um Blättern, Antippen zum Weiterblättern, Hintergrund und Kopfzeile mit Fortschritt.
/// Die Seiten selbst zeichnen nur ihren Inhalt und bekommen mit, ob sie gerade im Bild sind,
/// damit Zahlen und Grafiken erst dann loslaufen.
public struct StoryPager<Page: Hashable, Title: View, PageContent: View>: View {
    private let pages: [Page]
    @Binding private var current: Page?
    private let theme: (Page) -> StoryTheme
    private let onClose: () -> Void
    private let title: Title
    private let content: (Page, Bool) -> PageContent

    /// - Parameters:
    ///   - pages: Seiten in Story-Reihenfolge.
    ///   - current: sichtbare Seite; `nil` = erste Seite.
    ///   - theme: Farbe einer Seite.
    ///   - title: Text links in der Kopfzeile, z. B. „Gravity Wrapped 2026“.
    ///   - content: Inhalt einer Seite; der zweite Wert sagt, ob sie gerade sichtbar ist.
    public init(
        pages: [Page],
        current: Binding<Page?>,
        theme: @escaping (Page) -> StoryTheme,
        onClose: @escaping () -> Void,
        @ViewBuilder title: () -> Title,
        @ViewBuilder content: @escaping (Page, Bool) -> PageContent
    ) {
        self.pages = pages
        _current = current
        self.theme = theme
        self.onClose = onClose
        self.title = title()
        self.content = content
    }

    public var body: some View {
        let active = current ?? pages.first
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(Array(pages.enumerated()), id: \.element) { index, page in
                    let isActive = page == active
                    ZStack {
                        StoryBackdrop(theme: theme(page), seed: index, isActive: isActive)
                        content(page, isActive)
                            .foregroundStyle(theme(page).ink)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .padding(.horizontal, 28)
                            .padding(.top, 112)
                            .padding(.bottom, 48)
                    }
                    .containerRelativeFrame([.horizontal, .vertical])
                    .contentShape(.rect)
                    .onTapGesture { advance(from: index) }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $current)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea()
        .background(StoryTheme.night.background)
        .sensoryFeedback(.selection, trigger: current)
        .overlay(alignment: .top) {
            StoryHeader(
                pageCount: pages.count,
                activeIndex: active.flatMap { pages.firstIndex(of: $0) } ?? 0,
                ink: active.map(theme)?.ink ?? .white,
                onClose: onClose
            ) {
                title
            }
            .animation(.easeInOut(duration: 0.3), value: active)
        }
        .statusBarHidden()
    }

    /// Antippen blättert weiter, wie bei einer Story.
    private func advance(from index: Int) {
        guard pages.indices.contains(index + 1) else { return }
        StoryNavigation.scroll($current, to: pages[index + 1])
    }
}

/// Blättern in einer Story von außen, z. B. „Nochmal“ auf der letzten Seite.
public enum StoryNavigation {
    @MainActor
    public static func scroll<Page>(_ current: Binding<Page?>, to page: Page?) {
        withAnimation(.smooth(duration: 0.6)) { current.wrappedValue = page }
    }
}

/// Kopfzeile einer Story: Fortschritt in Strichen, darunter Titel und Schließen.
/// Ohne Hintergrund, damit nichts die Farbseite unterbricht.
public struct StoryHeader<Title: View>: View {
    private let pageCount: Int
    private let activeIndex: Int
    private let ink: Color
    private let onClose: () -> Void
    private let title: Title

    public init(pageCount: Int, activeIndex: Int, ink: Color, onClose: @escaping () -> Void, @ViewBuilder title: () -> Title) {
        self.pageCount = pageCount
        self.activeIndex = activeIndex
        self.ink = ink
        self.onClose = onClose
        self.title = title()
    }

    public var body: some View {
        VStack(spacing: GravitySpacing.small) {
            if pageCount > 1 {
                HStack(spacing: 4) {
                    ForEach(0..<pageCount, id: \.self) { index in
                        Capsule()
                            .fill(ink.opacity(index <= activeIndex ? 0.95 : 0.25))
                            .frame(height: 3)
                    }
                }
                .animation(.easeOut(duration: 0.25), value: activeIndex)
                .accessibilityElement()
                .accessibilityLabel("Seite \(activeIndex + 1) von \(pageCount)")
            }
            HStack {
                title
                    .font(.gravity(.subheadline, weight: .heavy))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.gravity(size: 15, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(ink.opacity(0.16), in: .circle)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, GravitySpacing.medium)
        .padding(.top, GravitySpacing.xSmall)
    }
}

/// Kapsel-Knopf auf der letzten Story-Seite („Teilen“, „Nochmal“, „Fertig“).
public struct StoryCapsuleLabel: View {
    private let title: String
    private let systemImage: String
    private let isFilled: Bool

    public init(_ title: String, systemImage: String, isFilled: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.isFilled = isFilled
    }

    public var body: some View {
        Label(title, systemImage: systemImage)
            .font(.gravity(.subheadline, weight: .bold))
            .lineLimit(1)
            .padding(.horizontal, GravitySpacing.medium)
            .frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(isFilled ? Color.black : Color.white)
            .background(isFilled ? Color.white : Color.white.opacity(0.14), in: .capsule)
            .contentShape(.capsule)
    }
}

/// Rendert eine Teilen-Karte als Bild im Story-Format (360 × 560 pt, dreifach = 1080 × 1680 px).
@MainActor
public enum StoryShareImage {
    public static func render(_ card: some View) -> Image? {
        let renderer = ImageRenderer(content: card.frame(width: 360, height: 560))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}
