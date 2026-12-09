import SwiftUI

/// Grundform einer Seite, solange ihre Daten laden. Passt zu den Bausteinen, aus denen die echte Seite besteht,
/// damit beim Umschalten nichts springt.
public enum SkeletonLayout: Sendable {
    /// Tab-Startseite mit Kopfbereich und Kachel-Raster (Home, Körper).
    case dashboard
    /// Tab-Startseite mit Kopfkarte und Listen-Panels (Verlauf, Training).
    case list
    /// Detailseite: Wert und Diagramm im Kopf, darunter Kennzahlen und Panels.
    case detail
    /// Gestapelte Karten, z. B. Übungen im Training oder im Plan.
    case cards

    /// Detailseiten haben einen kleinen Titel, Tab-Startseiten einen großen.
    var usesInlineTitle: Bool {
        switch self {
        case .detail, .cards: true
        case .dashboard, .list: false
        }
    }

    /// Wie auf der fertigen Seite: Tab-Startseiten auf dem Sternenhimmel (`GravityScreen`), der Rest einfarbig.
    var backdrop: ScreenBackdrop {
        usesInlineTitle ? .plain : .overview
    }
}

/// Ganze Seite aus Platzhaltern mit Schimmer. Nutzt dieselben Ränder wie `GravityScreen` und `DetailScreen`.
public struct SkeletonScreen: View {
    private let layout: SkeletonLayout
    private let title: String?
    private let backdrop: ScreenBackdrop
    @Environment(\.showsStarField) private var showsStarField

    /// - Parameters:
    ///   - title: Titel der Navigationsleiste wie auf der fertigen Seite, damit er nicht nachspringt.
    ///   - backdrop: Hintergrund wie auf der fertigen Seite; ohne Angabe der übliche der Grundform.
    public init(_ layout: SkeletonLayout, title: String? = nil, backdrop: ScreenBackdrop? = nil) {
        self.layout = layout
        self.title = title
        self.backdrop = backdrop ?? layout.backdrop
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if layout != .cards {
                    hero
                        .padding(.horizontal, GravitySpacing.screenHorizontal)
                        .padding(.top, GravitySpacing.xSmall)
                        .padding(.bottom, GravitySpacing.xLarge)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            // Detailseiten haben keine Kopf-Fläche mehr, ihr Skeleton auch nicht.
                            if layout != .detail, !backdrop.showsStars(setting: showsStarField) { HeroBackground() }
                        }
                }
                VStack(alignment: .leading, spacing: GravitySpacing.large) {
                    content
                }
                .padding(.top, layout == .cards ? GravitySpacing.medium : 0)
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.bottom, GravitySpacing.xLarge)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .skeletonShimmer()
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(true)
        .starFieldLook(backdrop == .starField)
        .screenBackground(backdrop)
        .modifier(SkeletonTitle(title: title, isInline: layout.usesInlineTitle))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Wird geladen"))
    }

    // MARK: Kopfbereich

    @ViewBuilder private var hero: some View {
        switch layout {
        case .dashboard:
            VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                SkeletonBlock(width: 90, height: 14)
                SkeletonBlock(width: 200, height: 30, radius: 8)
                SkeletonBlock(height: 10, radius: 5)
                SkeletonBlock(height: 88, radius: GravityRadius.tile)
                SkeletonActionCircles()
            }
        case .list:
            VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                SkeletonPanel(height: 230)
                SkeletonChipRow(count: 1)
            }
        case .detail:
            VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                SkeletonBlock(width: 90, height: 12)
                SkeletonBlock(width: 160, height: 38, radius: 8)
                SkeletonBlock(height: 170, radius: 12)
                SkeletonBlock(height: 34, radius: 17)
            }
        case .cards:
            EmptyView()
        }
    }

    // MARK: Inhalt

    @ViewBuilder private var content: some View {
        switch layout {
        case .dashboard:
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
                    SkeletonBlock(width: 120, height: 16)
                    SkeletonTileGrid(rows: 2)
                }
            }
        case .list:
            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: GravitySpacing.small) {
                    SkeletonBlock(width: 150, height: 18)
                    SkeletonRowsPanel(rows: 3)
                }
            }
        case .detail:
            SkeletonBlock(height: 64, radius: GravityRadius.tile)
            SkeletonRowsPanel(rows: 4)
        case .cards:
            SkeletonBlock(width: 180, height: 40, radius: 8)
            SkeletonCard()
            SkeletonCard()
            SkeletonCard()
        }
    }
}

// MARK: - Teile

/// Fläche wie ein Panel, nur mit Platzhalter-Höhe.
public struct SkeletonPanel: View {
    private let height: CGFloat

    public init(height: CGFloat) {
        self.height = height
    }

    public var body: some View {
        RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
            .fill(GravityColor.surface.opacity(0.55))
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// Panel mit Listenzeilen: Symbol, zwei Textzeilen, Pfeil.
public struct SkeletonRowsPanel: View {
    private let rows: Int

    public init(rows: Int) {
        self.rows = rows
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { index in
                HStack(spacing: GravitySpacing.small) {
                    SkeletonBlock(width: 38, height: 38, radius: GravityRadius.icon)
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonBlock(width: index.isMultiple(of: 2) ? 170 : 130, height: 13)
                        SkeletonBlock(width: index.isMultiple(of: 2) ? 210 : 180, height: 10)
                    }
                    Spacer(minLength: 0)
                    SkeletonBlock(width: 8, height: 12, radius: 2)
                }
                .padding(.horizontal, GravitySpacing.medium)
                .padding(.vertical, GravitySpacing.small)
                if index < rows - 1 {
                    Rectangle()
                        .fill(GravityColor.hairline)
                        .frame(height: 1)
                        .padding(.leading, GravitySpacing.medium + 38 + GravitySpacing.small)
                }
            }
        }
        .background(GravityColor.surface.opacity(0.55), in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Kachel-Raster wie `TileGrid`: zwei Spalten, Titel, Wert und Mini-Diagramm je Kachel.
public struct SkeletonTileGrid: View {
    private let rows: Int

    public init(rows: Int) {
        self.rows = rows
    }

    public var body: some View {
        VStack(spacing: GravitySpacing.tileGap) {
            ForEach(0..<rows, id: \.self) { _ in
                HStack(spacing: GravitySpacing.tileGap) {
                    SkeletonTile()
                    SkeletonTile()
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Einzelne Kachel als Platzhalter.
public struct SkeletonTile: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            SkeletonBlock(width: 80, height: 12)
            SkeletonBlock(width: 64, height: 24, radius: 7)
            Spacer(minLength: 0)
            SkeletonBlock(height: 34, radius: 8)
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
        .background(GravityColor.surface.opacity(0.55), in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Reihe von Kapsel-Knöpfen wie `ActionChipRow`.
struct SkeletonChipRow: View {
    var count = 4

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            ForEach(0..<count, id: \.self) { index in
                SkeletonBlock(width: index == 0 ? 120 : 84, height: 34, radius: 17)
            }
        }
    }
}

/// Sieben Tagespunkte wie `WeekDots`.
/// Platzhalter für die runden Schnellzugriffe auf Home (`ActionCircleRow`).
struct SkeletonActionCircles: View {
    var body: some View {
        HStack {
            ForEach(0..<4, id: \.self) { _ in
                VStack(spacing: 7) {
                    SkeletonCircle(size: 54)
                    SkeletonBlock(width: 40, height: 10)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Setzt den Titel wie auf der fertigen Seite.
private struct SkeletonTitle: ViewModifier {
    let title: String?
    let isInline: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let title {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(isInline ? .inline : .automatic)
                .toolbarBackground(.hidden, for: .navigationBar)
        } else {
            content
        }
    }
}

#Preview("Skeletons") {
    TabView {
        NavigationStack { SkeletonScreen(.dashboard, title: "Home") }.tabItem { Text("Dashboard") }
        NavigationStack { SkeletonScreen(.list, title: "Verlauf") }.tabItem { Text("Liste") }
        NavigationStack { SkeletonScreen(.detail, title: "Volumen") }.tabItem { Text("Detail") }
        NavigationStack { SkeletonScreen(.cards, title: "Training") }.tabItem { Text("Karten") }
    }
    .preferredColorScheme(.dark)
}
