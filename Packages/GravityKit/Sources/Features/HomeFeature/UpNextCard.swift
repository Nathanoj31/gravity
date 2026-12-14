import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Zeile „Heute dran: Pull“ im Home-Kopf: welcher Tag des Splits dran ist, mit rundem roten Start-Knopf (PL-02).
///
/// Seit Runde 4 (5B) ohne eigene Fläche direkt unter der Begrüßung: Plan, Tag und Umfang links, rechts nur die Taste. Die Übungsliste
/// steht im Training-Tab. Gleiche Regel wie „Als Nächstes“ dort (`UpNextPlanDay`). Wurde heute schon
/// ein Tag des Plans trainiert, nennt die Karte ihn und die Taste tritt zurück, damit Home nicht zu einem
/// zweiten Training am selben Tag drängt.
struct UpNextCard: View {
    let upNext: UpNextPlanDay
    let hasActiveWorkout: Bool
    var now: Date = .now
    let onAction: @MainActor (HomeAction) -> Void

    var body: some View {
        HStack(spacing: GravitySpacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(caption)
                    .font(.gravity(.caption, weight: .bold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                Text(title)
                    .font(.gravity(.title3, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(detail)
                    .font(.gravity(.footnote, weight: isDoneToday ? .semibold : .regular))
                    .foregroundStyle(isDoneToday ? GravityColor.Status.success : GravityColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            startButton
        }
    }

    private var startButton: some View {
        Button(action: start) {
            Image(systemName: "play.fill")
                .font(.gravity(.title3, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 52, height: 52)
                .background(isProminent ? GravityColor.Action.primary : .clear, in: .circle)
                .overlay {
                    if !isProminent { Circle().strokeBorder(GravityColor.outline, lineWidth: 1.5) }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(isEmpty)
        .opacity(isEmpty ? 0.4 : 1)
        .accessibilityLabel(Text(buttonTitle))
    }

    private var isDoneToday: Bool {
        upNext.doneToday != nil && !hasActiveWorkout
    }

    private var isEmpty: Bool {
        !hasActiveWorkout && upNext.day.orderedExercises.isEmpty
    }

    private var caption: String {
        if hasActiveWorkout { return String(localized: "Läuft gerade") }
        // Feste Wochentage (Variante 2A, 14.12.2026): „Heute dran · Montag“, an freien Tagen „Ruhetag · Freitag dran“.
        if let date = upNext.date {
            return GravityFormat.upNextLead(scheduledFor: date, isDoneToday: upNext.doneToday != nil, now: now)
        }
        let lead = upNext.doneToday == nil ? String(localized: "Heute dran") : String(localized: "Als Nächstes")
        return "\(lead) · \(upNext.plan.name)"
    }

    private var title: String {
        hasActiveWorkout ? String(localized: "Training läuft") : upNext.day.name
    }

    /// „5 Übungen · 17 Sätze“, nach einem Training am selben Tag „Push erledigt“.
    private var detail: String {
        if hasActiveWorkout { return String(localized: "Tippe zum Fortsetzen") }
        if let done = upNext.doneToday { return String(localized: "\(done.name) erledigt") }
        let exercises = upNext.day.orderedExercises
        guard !exercises.isEmpty else { return String(localized: "Noch keine Übungen") }
        let sets = exercises.reduce(0) { $0 + $1.workingSetCount }
        let exerciseText = GravityFormat.count(exercises.count, "Übung", "Übungen")
        guard sets > 0 else { return exerciseText }
        return "\(exerciseText) · \(GravityFormat.count(sets, "Satz", "Sätze"))"
    }

    private var buttonTitle: String {
        hasActiveWorkout ? String(localized: "Fortsetzen") : String(localized: "\(upNext.day.name) starten")
    }

    /// Nach einem Training am selben Tag und an freien Tagen fester Pläne tritt die Taste zurück.
    private var isProminent: Bool {
        if hasActiveWorkout { return true }
        if let date = upNext.date, !Calendar.current.isDate(date, inSameDayAs: now) { return false }
        return upNext.doneToday == nil
    }

    private func start() {
        onAction(hasActiveWorkout ? .resumeWorkout : .startPlanDay(upNext.day.id))
    }
}
