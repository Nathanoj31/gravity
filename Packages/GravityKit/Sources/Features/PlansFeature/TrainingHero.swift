import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Was die große Karte oben im Training-Tab anbietet.
enum NextWorkout {
    /// Ein Training läuft schon.
    case running
    /// Nächster fälliger Tag des zuletzt genutzten Plans, bei festen Wochentagen mit Termin.
    case planDay(UpNextPlanDay)
    /// Kein Plan: freies Training.
    case free
}

/// Die laufende Woche für den Training-Tab: Tages-Pillen und eine kurze Zusammenfassung.
/// Es zählen dieselben Trainings wie in Kalender, Serie und Home (`countsAsTraining`): Gym-Trainings mit mindestens einem Satz.
struct TrainingWeek {
    let days: [DayPillStrip.Day]

    /// - Parameters:
    ///   - upcoming: Name des nächsten fälligen Plan-Tags; steht blass unter dem ersten offenen Tag ab heute.
    ///   - schedule: Plan mit festen Wochentagen; dann steht unter jedem offenen Tag ab heute dessen Plan-Tag (Variante 2A).
    init(
        workouts: [Workout],
        restDays: PlannedRestDays = PlannedRestDays(),
        upcoming: String? = nil,
        schedule: Plan? = nil,
        now: Date = .now
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = GravityFormat.locale
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: now)
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        let byDay = Dictionary(grouping: workouts.filter(\.countsAsTraining)) { calendar.startOfDay(for: $0.startedAt) }
        let counts = byDay.mapValues(\.count)
        // Zuhause- und GtG-Einheiten mit Inhalt; im Streifen als violetter Ring (Variante 5C).
        let homeDays = Set(workouts.filter { $0.trainingKind != .gym && !$0.isEmptySession }.map { calendar.startOfDay(for: $0.startedAt) })
        let letters = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        // Erster Tag ab heute ohne Training und ohne Ruhetag: dort steht der nächste Plan-Tag.
        let firstOpen = (0..<7).lazy
            .compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
            .first { $0 >= today && counts[$0] == nil && !restDays.contains($0, calendar: calendar) }
        days = (0..<7).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            let done = byDay[date]?.first
            return DayPillStrip.Day(
                date: date,
                weekday: letters[offset],
                dayOfMonth: calendar.component(.day, from: date),
                workouts: counts[date] ?? 0,
                isToday: date == today,
                isFuture: date > today,
                isRestDay: restDays.contains(date, calendar: calendar),
                hasHomeActivity: homeDays.contains(date),
                label: done.map(Self.label(for:)) ?? Self.plannedLabel(
                    on: date, today: today, firstOpen: firstOpen, upcoming: upcoming, schedule: schedule, calendar: calendar
                )
            )
        }
    }

    /// Blasse Vorschau an einem Tag ohne Training: mit festen Wochentagen der dort geplante Tag, sonst der nächste
    /// fällige Tag am ersten offenen Tag.
    private static func plannedLabel(
        on date: Date,
        today: Date,
        firstOpen: Date?,
        upcoming: String?,
        schedule: Plan?,
        calendar: Calendar
    ) -> String? {
        if let schedule {
            guard date >= today else { return nil }
            return schedule.scheduledDays(on: date, calendar: calendar).first.map { shortName($0.name) }
        }
        return date == firstOpen ? upcoming.map(shortName) : nil
    }

    /// Erstes Wort eines Plan-Tags („Pull · Tag B“ → „Pull“), sonst der Titel des Trainings.
    private static func label(for workout: Workout) -> String {
        shortName(workout.planDay?.name ?? workout.title ?? String(localized: "Frei"))
    }

    private static func shortName(_ name: String) -> String {
        name.split(whereSeparator: { $0 == " " || $0 == "·" || $0 == "-" }).first.map(String.init) ?? name
    }

    /// Kurzfassung für die Karte „Als Nächstes“; trennt Trainingstage von Trainings, damit „2×“ in der Pille verständlich ist.
    var summary: String {
        let trainingDays = days.count { $0.workouts > 0 }
        let sessions = days.reduce(0) { $0 + $1.workouts }
        if trainingDays == 0 {
            return String(localized: "Diese Woche noch kein Training")
        }
        let dayText = String(localized: "\(GravityFormat.count(trainingDays, "Trainingstag", "Trainingstage")) diese Woche")
        guard sessions > trainingDays else { return dayText }
        return String(localized: "\(dayText) · \(sessions) Trainings")
    }
}

/// Große Karte „Als Nächstes“: nächster Plan-Tag mit Übungen und Start-Knopf,
/// sonst laufendes oder freies Training (PL-02, WO-01).
struct NextWorkoutCard: View {
    let next: NextWorkout
    let canStart: Bool
    /// Stand der Woche, z. B. „1 Trainingstag diese Woche“; steht als Fußzeile in der Karte statt lose unter den Pillen.
    let weekSummary: String
    let onAction: @MainActor (TrainingAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text(caption)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(1)
            Text(title)
                .font(.gravity(.title, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail)
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if showsGymBag {
                GymBagChecklist(planDayID: planDayID)
            }
            PrimaryActionButton(buttonTitle, systemImage: "play.fill", action: start)
                .disabled(!isStartable)
                .padding(.top, GravitySpacing.xxSmall)
            secondaryActions
            weekFooter
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
    }

    /// Fußzeile mit dem Wochenstand, durch eine feine Linie von den Knöpfen getrennt.
    private var weekFooter: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Rectangle()
                .fill(GravityColor.hairline)
                .frame(height: 1)
            Label(weekSummary, systemImage: "calendar")
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, GravitySpacing.xxSmall)
    }

    /// Weitere Wege zu einem Training, bewusst leiser als der Start-Knopf und ohne Scrollen.
    @ViewBuilder
    private var secondaryActions: some View {
        if case .running = next {
            EmptyView()
        } else {
            HStack(spacing: GravitySpacing.xSmall) {
                if case .planDay = next {
                    SecondaryActionButton("Freies Training") { onAction(.startFreeWorkout) }
                        .disabled(!canStart)
                }
                SecondaryActionButton("Nachtragen") { onAction(.addPastWorkout) }
            }
        }
    }

    /// Die Gym-Tasche gilt vor dem Training, nicht während es läuft.
    private var showsGymBag: Bool {
        if case .running = next { return false }
        return true
    }

    private var planDayID: UUID? {
        if case .planDay(let upNext) = next { return upNext.day.id }
        return nil
    }

    private var caption: String {
        switch next {
        case .running:
            return String(localized: "Läuft gerade")
        case .planDay(let upNext):
            if let date = upNext.date {
                // Feste Wochentage (Variante 2A): „Heute dran · Montag“ statt Plan-Name.
                return [GravityFormat.upNextLead(scheduledFor: date, isDoneToday: upNext.doneToday != nil), upNext.plan.weekDescription]
                    .compactMap(\.self).joined(separator: " · ")
            }
            return [String(localized: "Als Nächstes"), upNext.plan.name, upNext.plan.weekDescription]
                .compactMap(\.self).joined(separator: " · ")
        case .free:
            return String(localized: "Heute")
        }
    }

    private var title: String {
        switch next {
        case .running: String(localized: "Training läuft")
        case .planDay(let upNext): upNext.day.name
        case .free: String(localized: "Freies Training")
        }
    }

    private var detail: String {
        switch next {
        case .running:
            return String(localized: "Mach da weiter, wo du aufgehört hast.")
        case .planDay(let upNext):
            let names = upNext.day.orderedExercises.compactMap { $0.exercise?.name }
            guard !names.isEmpty else { return String(localized: "Noch keine Übungen. Tippe auf den Plan, um welche hinzuzufügen.") }
            return String(localized: "\(GravityFormat.count(names.count, "Übung", "Übungen")) · \(names.joined(separator: ", "))")
        case .free:
            return String(localized: "Übungen wählst du unterwegs. Für feste Abläufe lege unten einen Plan an.")
        }
    }

    private var buttonTitle: String {
        switch next {
        case .running: String(localized: "Fortsetzen")
        case .planDay(let upNext): String(localized: "\(upNext.day.name) starten")
        case .free: String(localized: "Training starten")
        }
    }

    private var isStartable: Bool {
        switch next {
        case .running: true
        case .planDay(let upNext): canStart && !upNext.day.orderedExercises.isEmpty
        case .free: canStart
        }
    }

    private func start() {
        switch next {
        case .running: onAction(.resumeWorkout)
        case .planDay(let upNext): onAction(.startPlanDay(upNext.day.id))
        case .free: onAction(.startFreeWorkout)
        }
    }
}

/// Leiser Kapsel-Knopf unter dem Start-Knopf (Variante 4C, 09.12.2026): feiner Rand, weiße Schrift, kein Symbol, teilt sich die Breite.
struct SecondaryActionButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, minHeight: 40)
                .overlay(Capsule().strokeBorder(GravityColor.textPrimary.opacity(0.14), lineWidth: 1.5))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
