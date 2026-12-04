import SwiftUI

/// Eine Schnellaktion als Pille: farbiges Symbol und kurzer Titel.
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
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, GravitySpacing.medium)
            .frame(minHeight: 40)
            .background(GravityColor.surface.opacity(0.85), in: .capsule)
            .overlay(Capsule().strokeBorder(GravityColor.hairline, lineWidth: 1))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Waagerecht scrollende Reihe von `ActionChip`s, bis an den Bildschirmrand.
public struct ActionChipRow<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GravitySpacing.xSmall) {
                content
            }
        }
        .contentMargins(.horizontal, GravitySpacing.screenHorizontal, for: .scrollContent)
        .scrollIndicators(.hidden)
        .fullBleed()
    }
}

/// Wochenleiste Mo–So: trainierte Tage gefüllt, heute umrandet.
public struct WeekDots: View {
    private let days: [Day]

    public struct Day: Identifiable, Hashable, Sendable {
        public let label: String
        public let isDone: Bool
        public let isToday: Bool

        public var id: String { label }

        public init(label: String, isDone: Bool, isToday: Bool) {
            self.label = label
            self.isDone = isDone
            self.isToday = isToday
        }
    }

    private let color: Color

    public init(days: [Day], color: Color = GravityColor.accent) {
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
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(GravityColor.textPrimary)
                        }
                    }
                    .overlay {
                        if day.isToday {
                            Circle().strokeBorder(GravityColor.textPrimary.opacity(0.8), lineWidth: 2)
                        }
                    }
                    .frame(width: 32, height: 32)
                    Text(day.label)
                        .font(.caption.weight(day.isToday ? .bold : .medium))
                        .foregroundStyle(day.isToday ? GravityColor.textPrimary : GravityColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.label)
                .accessibilityValue(day.isDone ? "trainiert" : "kein Training")
            }
        }
    }
}
