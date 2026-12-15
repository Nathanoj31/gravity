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
    /// Erster Tag ab heute ohne Training und ohne Ruhetag: Dort sitzt in der Wochenliste der Start-Knopf.
    /// `nil`, wenn die Woche schon voll ist.
    let focusDate: Date?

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
        focusDate = firstOpen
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
                label: done.map(Self.label(for:))
                    ?? Self.scheduledLabel(on: date, today: today, schedule: schedule, calendar: calendar)
                    ?? (schedule == nil && date == firstOpen ? upcoming.map(Self.shortName) : nil)
            )
        }
    }

    /// Blasse Vorschau bei festen Wochentagen: der an diesem Tag (ab heute) geplante Plan-Tag.
    private static func scheduledLabel(on date: Date, today: Date, schedule: Plan?, calendar: Calendar) -> String? {
        guard let schedule, date >= today else { return nil }
        return schedule.scheduledDays(on: date, calendar: calendar).first.map { shortName($0.name) }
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

/// Training-Tab oben (Design-Review 15.12.2026, Variante 7C): die Woche als Liste Mo bis So statt Tages-Pillen
/// und eigener Karte. Erledigte Tage mit Haken, Ruhetage grau, geplante Tage mit ihrem Plan-Tag. Der erste offene
/// Tag ab heute trägt den nächsten Plan-Tag als Auswahl („Pull ⌄“) und den Start-Knopf; ist die Woche voll,
/// steht er in einer Zeile „Als Nächstes“ darunter. So zeigt der Tab, was Home nicht zeigt: die ganze Woche.
struct WeekPlanCard: View {
    let next: NextWorkout
    let week: TrainingWeek
    let canStart: Bool
    let onAction: @MainActor (TrainingAction) -> Void
    /// Antippen eines leeren Tages: Ruhetag planen.
    let onSelectDay: @MainActor (DayPillStrip.Day) -> Void
    var now: Date = .now
    /// Selbst gewählter Plan-Tag (Variante A, 15.12.2026): „Pull ⌄“ öffnet die Auswahl, z. B. nochmal Push.
    @State private var chosenDayID: UUID?

    /// Was die Karte zeigt: der Vorschlag oder der selbst gewählte Tag desselben Plans.
    private var shown: NextWorkout {
        if case .planDay(let upNext) = next { return .planDay(upNext.choosing(dayID: chosenDayID)) }
        return next
    }

    /// Tag mit dem Start-Knopf: läuft ein Training, heute; bei festen Wochentagen der geplante Tag;
    /// sonst der erste offene Tag. `nil`, wenn der Tag nicht mehr in dieser Woche liegt.
    private var focusDate: Date? {
        switch next {
        case .running:
            return week.days.first(where: \.isToday)?.id
        case .planDay(let upNext):
            guard let date = upNext.date else { return week.focusDate }
            // Schon trainiert (z. B. heute Push erledigt): Der Tag behält seinen Haken, der Start steht als
            // „Als Nächstes“ unter der Woche statt an einem Wochentag, an dem dieser Plan-Tag nicht geplant ist.
            guard let day = week.days.first(where: { Calendar.current.isDate($0.id, inSameDayAs: date) }) else { return nil }
            return day.workouts > 0 ? nil : day.id
        case .free:
            return week.focusDate
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ForEach(week.days) { day in
                Rectangle()
                    .fill(GravityColor.hairline)
                    .frame(height: 1)
                if day.id == focusDate {
                    focusRow(weekday: day.weekday, isToday: day.isToday)
                } else {
                    dayRow(day)
                }
            }
            if focusDate == nil {
                Rectangle()
                    .fill(GravityColor.hairline)
                    .frame(height: 1)
                focusRow(weekday: nil, isToday: false)
            }
            if showsGymBag {
                GymBagChecklist(planDayID: planDayID)
                    .padding(.top, GravitySpacing.small)
            }
            secondaryActions
                .padding(.top, GravitySpacing.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(GravitySpacing.medium)
        .panelSurface()
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            SectionTitle(String(localized: "Diese Woche"))
            Spacer(minLength: GravitySpacing.small)
            Text(week.summary)
                .font(.gravity(.caption))
                .foregroundStyle(GravityColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.bottom, GravitySpacing.small)
    }

    /// Erledigter, freier oder geplanter Tag. Leere Tage lassen sich antippen, um einen Ruhetag zu planen.
    @ViewBuilder
    private func dayRow(_ day: DayPillStrip.Day) -> some View {
        let row = HStack(spacing: GravitySpacing.small) {
            weekdayText(day.weekday, isToday: day.isToday)
            Text(dayTitle(day))
                .font(.gravity(.subheadline, weight: day.isToday ? .semibold : .regular))
                .foregroundStyle(dayColor(day))
                .lineLimit(1)
            Spacer(minLength: GravitySpacing.small)
            if day.workouts > 0 || day.hasHomeActivity {
                Image(systemName: "checkmark")
                    .font(.gravity(.footnote, weight: .bold))
                    .foregroundStyle(GravityColor.Status.success)
                    .accessibilityLabel(Text("Erledigt"))
            }
        }
        .padding(.vertical, GravitySpacing.small)
        .contentShape(.rect)
        if day.workouts == 0, !day.hasHomeActivity {
            Button { onSelectDay(day) } label: { row }
                .buttonStyle(.plain)
                .accessibilityHint("Ruhetag planen; geplante Ruhetage brechen die Serie nicht")
        } else {
            row
        }
    }

    /// Zeile mit dem nächsten Training: Plan-Tag als Auswahl, darunter der Umfang, rechts der Start-Knopf.
    private func focusRow(weekday: String?, isToday: Bool) -> some View {
        HStack(alignment: .center, spacing: GravitySpacing.small) {
            weekdayText(weekday ?? "", isToday: isToday || weekday == nil)
            VStack(alignment: .leading, spacing: 2) {
                if weekday == nil || isChosen {
                    Text(caption)
                        .font(.gravity(.caption, weight: .semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(1)
                }
                titleView
                Text(detail)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: GravitySpacing.small)
            Button(buttonTitle, action: start)
                .font(.gravity(.subheadline, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .padding(.horizontal, GravitySpacing.medium)
                .frame(minHeight: 38)
                .background(GravityColor.Action.primary, in: .capsule)
                .contentShape(.capsule)
                .buttonStyle(.plain)
                .disabled(!isStartable)
                .opacity(isStartable ? 1 : 0.4)
                .accessibilityLabel(Text(accessibilityStartTitle))
        }
        .padding(.vertical, GravitySpacing.small)
    }

    private func weekdayText(_ weekday: String, isToday: Bool) -> some View {
        Text(weekday)
            .font(.gravity(.footnote, weight: isToday ? .bold : .regular))
            .foregroundStyle(isToday ? GravityColor.textPrimary : GravityColor.textSecondary)
            .frame(width: 28, alignment: .leading)
    }

    private func dayTitle(_ day: DayPillStrip.Day) -> String {
        if day.workouts > 1 { return String(localized: "\(day.label ?? String(localized: "Gym")) + \(day.workouts - 1)") }
        if day.workouts == 1 { return day.label ?? String(localized: "Gym") }
        if day.hasHomeActivity { return String(localized: "Zuhause") }
        if day.isRestDay { return String(localized: "Ruhetag") }
        return day.label ?? "–"
    }

    private func dayColor(_ day: DayPillStrip.Day) -> Color {
        if day.workouts > 0 || day.hasHomeActivity { return GravityColor.textPrimary }
        if day.label != nil, !day.isRestDay { return GravityColor.textSecondary }
        return GravityColor.textTertiary
    }

    @ViewBuilder private var titleView: some View {
        let font = Font.gravity(.headline, weight: .bold)
        if case .planDay(let upNext) = shown {
            TitleMenu(title, font: font, options: dayOptions(upNext)) { id in
                withAnimation(.snappy) { chosenDayID = id == suggestedDayID ? nil : id }
            }
        } else {
            Text(title)
                .font(font)
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func dayOptions(_ upNext: UpNextPlanDay) -> [TitleMenuOption] {
        upNext.plan.orderedDays.map { day in
            TitleMenuOption(id: day.id, title: day.name, lastDone: day.lastFinishedAt, isSelected: day.id == upNext.day.id, now: now)
        }
    }

    private var suggestedDayID: UUID? {
        if case .planDay(let upNext) = next { return upNext.day.id }
        return nil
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

    private var isChosen: Bool {
        if case .planDay(let upNext) = shown { return upNext.isChosen }
        return false
    }

    /// Die Gym-Tasche gilt vor dem Training, nicht während es läuft.
    private var showsGymBag: Bool {
        if case .running = shown { return false }
        return true
    }

    private var planDayID: UUID? {
        if case .planDay(let upNext) = shown { return upNext.day.id }
        return nil
    }

    private var caption: String {
        switch shown {
        case .running:
            return String(localized: "Läuft gerade")
        case .planDay(let upNext):
            if upNext.isChosen {
                return [String(localized: "Ausgewählt"), upNext.plan.name].joined(separator: " · ")
            }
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
        switch shown {
        case .running: String(localized: "Training läuft")
        case .planDay(let upNext): upNext.day.name
        case .free: String(localized: "Freies Training")
        }
    }

    private var detail: String {
        switch shown {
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

    /// Kurz, weil der Knopf in der Zeile steht; VoiceOver hört den ganzen Titel.
    private var buttonTitle: String {
        if case .running = shown { return String(localized: "Fortsetzen") }
        return String(localized: "Starten")
    }

    private var accessibilityStartTitle: String {
        switch shown {
        case .running: String(localized: "Fortsetzen")
        case .planDay(let upNext): String(localized: "\(upNext.day.name) starten")
        case .free: String(localized: "Training starten")
        }
    }

    private var isStartable: Bool {
        switch shown {
        case .running: true
        case .planDay(let upNext): canStart && !upNext.day.orderedExercises.isEmpty
        case .free: canStart
        }
    }

    private func start() {
        switch shown {
        case .running: onAction(.resumeWorkout)
        case .planDay(let upNext): onAction(.startPlanDay(upNext.day.id))
        case .free: onAction(.startFreeWorkout)
        }
        // Nach dem Start gilt wieder Gravitys Vorschlag.
        chosenDayID = nil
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
