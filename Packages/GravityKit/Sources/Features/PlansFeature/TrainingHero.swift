import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Was die große Karte oben im Training-Tab anbietet.
enum NextWorkout {
    /// Ein Training läuft schon.
    case running
    /// Nächster fälliger Tag des zuletzt genutzten Plans.
    case planDay(Plan, PlanDay)
    /// Kein Plan: freies Training.
    case free
}

/// Woche als Tages-Pillen wie bei Bevel: trainierte Tage mit Hantel, Ruhetage mit „Zz“.
/// Es zählen dieselben Trainings wie in Kalender, Serie und Home (`countsAsTraining`): Gym-Trainings mit mindestens einem Satz.
struct TrainingWeekStrip: View {
    let workouts: [Workout]
    var now = Date.now

    var body: some View {
        DayPillStrip(days: days)
    }

    private var days: [DayPillStrip.Day] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = GravityFormat.locale
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: now)
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        let counts = Dictionary(grouping: workouts.filter(\.countsAsTraining)) { calendar.startOfDay(for: $0.startedAt) }
            .mapValues(\.count)
        let letters = ["M", "D", "M", "D", "F", "S", "S"]
        return (0..<7).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            return DayPillStrip.Day(
                date: date,
                weekday: letters[offset],
                dayOfMonth: calendar.component(.day, from: date),
                workouts: counts[date] ?? 0,
                isToday: date == today,
                isFuture: date > today
            )
        }
    }
}

/// Große Karte „Als Nächstes“: nächster Plan-Tag mit Übungen und Start-Knopf,
/// sonst laufendes oder freies Training (PL-02, WO-01).
struct NextWorkoutCard: View {
    let next: NextWorkout
    let canStart: Bool
    let onAction: @MainActor (TrainingAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text(caption)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
            Text(title)
                .font(.title.bold())
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryActionButton(buttonTitle, systemImage: "play.fill", action: start)
                .disabled(!isStartable)
                .padding(.top, GravitySpacing.xxSmall)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
    }

    private var caption: String {
        switch next {
        case .running: String(localized: "Läuft gerade")
        case .planDay(let plan, _):
            [String(localized: "Als Nächstes"), plan.name, plan.weekDescription].compactMap(\.self).joined(separator: " · ")
        case .free: String(localized: "Heute")
        }
    }

    private var title: String {
        switch next {
        case .running: String(localized: "Training läuft")
        case .planDay(_, let day): day.name
        case .free: String(localized: "Freies Training")
        }
    }

    private var detail: String {
        switch next {
        case .running:
            return String(localized: "Mach da weiter, wo du aufgehört hast.")
        case .planDay(_, let day):
            let names = day.orderedExercises.compactMap { $0.exercise?.name }
            guard !names.isEmpty else { return String(localized: "Noch keine Übungen. Tippe auf den Plan, um welche hinzuzufügen.") }
            return String(localized: "\(names.count) Übungen · \(names.joined(separator: ", "))")
        case .free:
            return String(localized: "Übungen wählst du unterwegs. Für feste Abläufe lege unten einen Plan an.")
        }
    }

    private var buttonTitle: String {
        switch next {
        case .running: String(localized: "Fortsetzen")
        case .planDay(_, let day): String(localized: "\(day.name) starten")
        case .free: String(localized: "Training starten")
        }
    }

    private var isStartable: Bool {
        switch next {
        case .running: true
        case .planDay(_, let day): canStart && !day.orderedExercises.isEmpty
        case .free: canStart
        }
    }

    private func start() {
        switch next {
        case .running: onAction(.resumeWorkout)
        case .planDay(_, let day): onAction(.startPlanDay(day.id))
        case .free: onAction(.startFreeWorkout)
        }
    }
}
