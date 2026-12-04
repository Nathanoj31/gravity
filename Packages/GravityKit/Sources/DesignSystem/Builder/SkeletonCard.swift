import SwiftUI

/// Platzhalter-Karte für leere Zustände: zeigt, wie eine Übungskarte später aussieht.
public struct SkeletonCard: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(spacing: GravitySpacing.small) {
                block(width: 44, height: 44, radius: 12)
                VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                    block(width: 170, height: 12)
                    block(width: 100, height: 10)
                }
                Spacer()
                Circle().fill(Self.fill).frame(width: 36, height: 36)
            }
            HStack(spacing: GravitySpacing.xSmall) {
                block(height: 38, radius: 12)
                block(height: 38, radius: 12)
            }
            HStack(spacing: GravitySpacing.xSmall) {
                block(height: 10)
                block(height: 10)
            }
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface.opacity(0.55), in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityHidden(true)
    }

    private static var fill: Color { .white.opacity(0.05) }

    private func block(width: CGFloat? = nil, height: CGFloat, radius: CGFloat = 6) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Self.fill)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

/// Leerer Zustand mit angedeuteten Karten dahinter, Titel, Hinweis und einem Knopf.
public struct SkeletonEmptyState: View {
    private let title: String
    private let message: String
    private let buttonTitle: String
    private let action: () -> Void

    public init(_ title: String, message: String, buttonTitle: String, action: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.buttonTitle = buttonTitle
        self.action = action
    }

    public var body: some View {
        ZStack {
            VStack(spacing: GravitySpacing.small) {
                SkeletonCard()
                SkeletonCard()
                SkeletonCard()
            }
            .mask {
                LinearGradient(colors: [.black, .black.opacity(0.2)], startPoint: .top, endPoint: .bottom)
            }
            VStack(spacing: GravitySpacing.small) {
                Text(title)
                    .font(.title3.bold())
                    .foregroundStyle(GravityColor.textPrimary)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(GravityColor.textSecondary)
                    .multilineTextAlignment(.center)
                Button(action: action) {
                    Label(buttonTitle, systemImage: "plus")
                        .font(.headline)
                        .padding(.horizontal, GravitySpacing.medium)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .padding(.top, GravitySpacing.xSmall)
            }
            .padding(GravitySpacing.large)
        }
    }
}
