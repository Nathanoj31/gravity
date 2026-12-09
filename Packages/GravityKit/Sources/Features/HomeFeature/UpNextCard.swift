import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Karte „Heute: Pull“ auf Home: welcher Tag des Splits dran ist, mit Start-Knopf (PL-02).
///
/// Gleiche Regel wie „Als Nächstes“ im Training-Tab (`UpNextPlanDay`): Tag nach dem zuletzt trainierten
/// des zuletzt genutzten Plans. Wurde heute schon ein Tag des Plans trainiert, nennt die Karte ihn und
/// bietet den nächsten nur leise an, damit Home nicht zu einem zweiten Training am selben Tag drängt.
struct UpNextCard: View {
    let upNext: UpNextPlanDay
    let hasActiveWorkout: Bool
    let onAction: @MainActor (HomeAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Text(caption)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: GravitySpacing.small)
                if let done = upNext.doneToday, !hasActiveWorkout {
                    Label(String(localized: "\(done.name) erledigt"), systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GravityColor.Status.success)
                        .lineLimit(1)
                }
            }
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !hasActiveWorkout {
                Text(exerciseSummary)
                    .font(.subheadline)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PrimaryActionButton(buttonTitle, systemImage: "play.fill", isProminent: isProminent, action: start)
                .disabled(!hasActiveWorkout && upNext.day.orderedExercises.isEmpty)
                .padding(.top, GravitySpacing.xxSmall)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
    }

    private var caption: String {
        if hasActiveWorkout { return String(localized: "Läuft gerade") }
        let lead = upNext.doneToday == nil ? String(localized: "Heute") : String(localized: "Als Nächstes")
        return "\(lead) · \(upNext.plan.name)"
    }

    private var title: String {
        hasActiveWorkout ? String(localized: "Training läuft") : upNext.day.name
    }

    private var exerciseSummary: String {
        let names = upNext.day.orderedExercises.compactMap { $0.exercise?.name }
        guard !names.isEmpty else { return String(localized: "Noch keine Übungen. Füge im Training-Tab welche hinzu.") }
        return String(localized: "\(GravityFormat.count(names.count, "Übung", "Übungen")) · \(names.joined(separator: ", "))")
    }

    private var buttonTitle: String {
        hasActiveWorkout ? String(localized: "Fortsetzen") : String(localized: "\(upNext.day.name) starten")
    }

    /// Nach einem Training am selben Tag tritt der Knopf zurück.
    private var isProminent: Bool {
        hasActiveWorkout || upNext.doneToday == nil
    }

    private func start() {
        onAction(hasActiveWorkout ? .resumeWorkout : .startPlanDay(upNext.day.id))
    }
}
