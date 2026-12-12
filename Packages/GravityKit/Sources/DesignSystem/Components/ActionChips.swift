import SwiftUI

/// Eine Schnellaktion als Pille: farbiges Symbol und kurzer Titel.
///
/// Die Symbolfarbe zeigt die Datenkategorie dessen, was die Aktion anlegt oder öffnet
/// (`GravityColor.Data`, z. B. alles rund um Körperwerte in `Data.body`), nie einen Status.
/// Der Titel wird nie abgeschnitten: lieber kurz formulieren (ein bis zwei Wörter).
public struct ActionChip: View {
    private let title: String
    private let systemImage: String
    private let color: Color
    private let action: () -> Void

    public init(_ title: String, systemImage: String, color: Color, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.color = color
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: GravitySpacing.xSmall) {
                Image(systemName: systemImage)
                    .font(.gravity(.subheadline, weight: .bold))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
            }
            .fixedSize()
            .padding(.horizontal, GravitySpacing.medium)
            .frame(minHeight: 40)
            .background(GravityColor.surface.opacity(0.85), in: .capsule)
            .overlay(Capsule().strokeBorder(GravityColor.hairline, lineWidth: 1))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Reihe von `ActionChip`s bis an den Bildschirmrand.
///
/// Passen alle Pillen in die Breite, stehen sie fest nebeneinander. Sonst scrollt die Reihe waagerecht,
/// und rechts blendet ein Verlauf aus, solange noch mehr kommt. So ist nie unklar, ob eine Pille
/// abgeschnitten ist oder ob man weiterwischen kann.
public struct ActionChipRow<Content: View>: View {
    private let content: Content
    @State private var hasMoreTrailing = true

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: GravitySpacing.xSmall) {
                content
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .frame(maxWidth: .infinity, alignment: .leading)

            ScrollView(.horizontal) {
                HStack(spacing: GravitySpacing.xSmall) {
                    content
                }
            }
            .contentMargins(.horizontal, GravitySpacing.screenHorizontal, for: .scrollContent)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.x + geometry.containerSize.width < geometry.contentSize.width - 1
            } action: { _, hasMore in
                hasMoreTrailing = hasMore
            }
            .mask { TrailingFadeMask(isFading: hasMoreTrailing) }
        }
        .fullBleed()
    }
}

/// Maske, die den rechten Rand ausblendet, solange es dort noch Inhalt gibt.
struct TrailingFadeMask: View {
    let isFading: Bool

    var body: some View {
        HStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black, isFading ? .clear : .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: 48)
        }
        .animation(.easeOut(duration: 0.2), value: isFading)
    }
}

/// Wochenleiste Mo–So: trainierte Tage gefüllt (Datenfarbe Kraft, nicht die Aktionsfarbe), heute umrandet.
public struct WeekDots: View {
    private let days: [Day]

    public struct Day: Identifiable, Hashable, Sendable {
        public let label: String
        public let isDone: Bool
        public let isToday: Bool
        /// Geplanter Ruhetag: leiser Mond statt leerem Kreis.
        public let isRestDay: Bool

        public var id: String { label }

        public init(label: String, isDone: Bool, isToday: Bool, isRestDay: Bool = false) {
            self.label = label
            self.isDone = isDone
            self.isToday = isToday
            self.isRestDay = isRestDay
        }
    }

    private let color: Color

    public init(days: [Day], color: Color = GravityColor.Data.strength) {
        self.days = days
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(day.isDone ? color : GravityColor.surface)
                        if day.isDone {
                            Image(systemName: "checkmark")
                                .font(.gravity(.caption, weight: .heavy))
                                .foregroundStyle(GravityColor.textPrimary)
                        } else if day.isRestDay {
                            Image(systemName: "moon.zzz.fill")
                                .font(.gravity(.caption2, weight: .bold))
                                .foregroundStyle(GravityColor.textTertiary)
                        }
                    }
                    .overlay {
                        if day.isToday {
                            Circle().strokeBorder(GravityColor.textPrimary.opacity(0.8), lineWidth: 2)
                        }
                    }
                    .frame(width: 32, height: 32)
                    Text(day.label)
                        .font(.gravity(.caption, weight: day.isToday ? .bold : .medium))
                        .foregroundStyle(day.isToday ? GravityColor.textPrimary : GravityColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.label)
                .accessibilityValue(day.isDone ? "trainiert" : (day.isRestDay ? "Ruhetag" : "kein Training"))
            }
        }
    }
}
