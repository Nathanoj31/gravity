import SwiftUI

/// Platzhalter-Karte für leere Zustände und beim Laden: zeigt, wie eine Übungskarte später aussieht.
public struct SkeletonCard: View {
    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(spacing: GravitySpacing.small) {
                SkeletonBlock(width: 44, height: 44, radius: 12)
                VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                    SkeletonBlock(width: 170, height: 12)
                    SkeletonBlock(width: 100, height: 10)
                }
                Spacer()
                SkeletonCircle(size: 36)
            }
            HStack(spacing: GravitySpacing.xSmall) {
                SkeletonBlock(height: 38, radius: 12)
                SkeletonBlock(height: 38, radius: 12)
            }
            HStack(spacing: GravitySpacing.xSmall) {
                SkeletonBlock(height: 10)
                SkeletonBlock(height: 10)
            }
        }
        .padding(GravitySpacing.medium)
        .background(GravityColor.surface.opacity(0.55), in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .accessibilityHidden(true)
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
                    .font(.gravity(.title3, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(message)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
                    .multilineTextAlignment(.center)
                Button(action: action) {
                    Label(buttonTitle, systemImage: "plus")
                        .font(.gravity(.headline))
                        .padding(.horizontal, GravitySpacing.medium)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.gravityOutline)
                .buttonBorderShape(.capsule)
                .padding(.top, GravitySpacing.xSmall)
            }
            .padding(GravitySpacing.large)
        }
    }
}
