import SwiftUI

/// Kleine Karte am Tag nach einem verpassten festen Plan-Tag (Variante 3C, 14.12.2026):
/// „Push am Montag verpasst“ mit „Push nachholen“ und „Pull wie geplant“. Verschwindet nach einer Wahl oder einem Training.
public struct MissedDayPrompt: View {
    private let missedName: String
    private let missedWeekday: String
    private let plannedName: String?
    private let canStart: Bool
    private let onCatchUp: () -> Void
    private let onKeep: () -> Void

    /// - Parameter plannedName: Heute geplanter Tag; `nil` an einem Ruhetag, dann heißt der zweite Knopf „Auslassen“.
    public init(
        missedName: String,
        missedWeekday: String,
        plannedName: String?,
        canStart: Bool,
        onCatchUp: @escaping () -> Void,
        onKeep: @escaping () -> Void
    ) {
        self.missedName = missedName
        self.missedWeekday = missedWeekday
        self.plannedName = plannedName
        self.canStart = canStart
        self.onCatchUp = onCatchUp
        self.onKeep = onKeep
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(missedName) am \(missedWeekday) verpasst")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                Text(plannedName == nil ? "Heute nachholen?" : "Was soll heute passieren?")
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: GravitySpacing.xSmall) { buttons }
                VStack(alignment: .leading, spacing: GravitySpacing.xSmall) { buttons }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
    }

    @ViewBuilder private var buttons: some View {
        Button(String(localized: "\(missedName) nachholen"), action: onCatchUp)
            .buttonStyle(.gravityFilled)
            .disabled(!canStart)
        Button(plannedName.map { String(localized: "\($0) wie geplant") } ?? String(localized: "Auslassen"), action: onKeep)
            .buttonStyle(.gravityOutline)
    }
}
