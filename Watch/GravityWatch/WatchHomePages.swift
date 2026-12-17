import GymOccupancyService
import SwiftUI
import WatchLink

/// Ohne laufendes Training: eigene Seiten, die Krone blättert (Wahl 15.12.2026, Anordnung A).
/// Reihenfolge fest: Heute, Woche, Gym, GtG (nur wenn an), letztes Training.
struct WatchHomePager: View {
    let model: WatchWorkoutModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var page: WatchPage = .today

    var body: some View {
        TabView(selection: $page) {
            WatchTodayPage(model: model).tag(WatchPage.today)
            WatchWeekPage(week: model.dashboard?.week).tag(WatchPage.week)
            WatchGymPage(gym: model.dashboard?.gym).tag(WatchPage.gym)
            if let gtg = model.gtg, gtg.isEnabled {
                GtGWatchView(model: model, gtg: gtg).tag(WatchPage.gtg)
            }
            WatchLastWorkoutPage(workout: model.dashboard?.lastWorkout).tag(WatchPage.last)
        }
        .tabViewStyle(.verticalPage)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.requestRefresh() }
        }
        // Tipp auf eine Komplikation öffnet die passende Seite.
        .onChange(of: model.requestedPage, initial: true) { _, requested in
            guard let requested else { return }
            page = requested
            model.requestedPage = nil
        }
    }
}

// MARK: - Gemeinsame Bausteine

/// Hinweis, solange das iPhone noch keinen Überblick geschickt hat.
private struct WaitingForPhone: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "iphone")
                .font(.title3)
                .foregroundStyle(WatchColor.tertiary)
            Text("Öffne Gravity einmal auf dem iPhone.")
                .font(.watch(.footnote))
                .foregroundStyle(WatchColor.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Heute (Wahl B: Übungsvorschau, Start-Knopf fest unten wie A)

struct WatchTodayPage: View {
    let model: WatchWorkoutModel
    /// Selbst gewählter Tag („Pull ⌄“), gilt bis Mitternacht.
    @State private var chosenDayID: UUID?
    @State private var chosenOn: Date?
    @State private var isPickingDay = false

    private var today: WatchDashboard.Today? { model.dashboard?.today }

    private var chosenDay: WatchDashboard.PlanDay? {
        guard let chosenDayID, let chosenOn, Calendar.current.isDateInToday(chosenOn) else { return nil }
        return today?.days.first { $0.id == chosenDayID }
    }

    var body: some View {
        Group {
            if let today {
                content(today)
            } else if model.dashboard == nil {
                WaitingForPhone()
            } else {
                VStack(spacing: 6) {
                    Text("Noch kein Plan")
                        .font(.watch(.headline))
                    Text("Leg am iPhone einen Plan an, dann steht hier, was heute dran ist.")
                        .font(.watch(.footnote))
                        .foregroundStyle(WatchColor.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .sheet(isPresented: $isPickingDay) {
            if let today {
                PlanDayPicker(days: today.days, selectedID: (chosenDay ?? today.day).id) { day in
                    chosenDayID = day.id
                    chosenOn = .now
                    isPickingDay = false
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ today: WatchDashboard.Today) -> some View {
        let isRest = chosenDay == nil && today.isRestDay(at: .now)
        let day = chosenDay ?? today.day
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                if isRest {
                    Text("Heute · Ruhetag").watchCaption()
                } else if let done = today.doneToday(at: .now), chosenDay == nil {
                    Text("Erledigt: \(done)").watchCaption(WatchColor.success)
                } else {
                    Text("Heute").watchCaption(WatchColor.strength)
                }
                Spacer(minLength: 4)
                if let minutes = day.minutes, !isRest {
                    Text("ca. \(minutes) Min")
                        .font(.watch(.caption2))
                        .foregroundStyle(WatchColor.tertiary)
                }
            }
            dayTitle(day, isRest: isRest, today: today)
            ExercisePreview(exercises: day.exercises, limit: 2)
            Spacer(minLength: 4)
            if isRest {
                Button {
                    isPickingDay = true
                } label: {
                    Label("Trotzdem trainieren", systemImage: "chevron.down")
                        .labelStyle(TrailingIconLabelStyle())
                        .font(.watch(.footnote, weight: .semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(OutlineCapsuleButtonStyle())
            } else {
                StartButton(isStarting: model.isStartingWorkout) {
                    model.startWorkout(planDayID: day.id)
                }
            }
        }
        .navigationTitle("Gravity")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func dayTitle(_ day: WatchDashboard.PlanDay, isRest: Bool, today: WatchDashboard.Today) -> some View {
        Button {
            isPickingDay = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(isRest ? String(localized: "Nächstes: \(day.name)") : day.name)
                        .font(.watch(size: isRest ? 19 : 24, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchColor.tertiary)
                }
                if isRest, let date = today.scheduledDate {
                    Text(date.formatted(.dateTime.weekday(.wide)))
                        .font(.watch(.caption2))
                        .foregroundStyle(WatchColor.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Anderen Plan-Tag wählen"))
    }
}

/// Erste Übungen des Tags mit Sätzen × Wdh., Rest als „+ 4 weitere“.
private struct ExercisePreview: View {
    let exercises: [WatchDashboard.Exercise]
    let limit: Int

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(exercises.prefix(limit).enumerated()), id: \.offset) { _, exercise in
                HStack {
                    Text(exercise.name)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(exercise.sets)
                        .foregroundStyle(WatchColor.tertiary)
                        .monospacedDigit()
                }
                .font(.watch(.caption))
                .padding(.vertical, 3)
                Divider().overlay(Color.white.opacity(0.08))
            }
            if exercises.count > limit {
                Text("+ \(exercises.count - limit) weitere")
                    .font(.watch(.caption))
                    .foregroundStyle(WatchColor.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 3)
            }
        }
    }
}

/// Roter Start-Knopf, leuchtend wie in den Entwürfen.
private struct StartButton: View {
    let isStarting: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isStarting {
                    ProgressView()
                        .controlSize(.mini)
                    Text("Startet …")
                } else {
                    Image(systemName: "play.fill")
                    Text("Starten")
                }
            }
            .font(.watch(.headline, weight: .bold))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(WatchColor.accent, in: .capsule)
            .watchGlow(WatchColor.accent, radius: 8)
        }
        .buttonStyle(.plain)
        .disabled(isStarting)
        .accessibilityHint(Text("Startet das Training auf dem iPhone"))
    }
}

/// Zweitknopf mit weißer Kontur (`.gravityOutline` der App).
private struct OutlineCapsuleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minHeight: 34)
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon.font(.caption2.weight(.bold))
        }
    }
}

/// Liste der Plan-Tage zum Wechseln, der aktuelle mit rotem Punkt.
private struct PlanDayPicker: View {
    let days: [WatchDashboard.PlanDay]
    let selectedID: UUID
    let onPick: (WatchDashboard.PlanDay) -> Void

    var body: some View {
        List(days) { day in
            Button {
                onPick(day)
            } label: {
                HStack {
                    Text(day.name)
                        .font(.watch(.body, weight: day.id == selectedID ? .semibold : .regular))
                    Spacer()
                    if let weekday = day.weekday {
                        Text(weekday)
                            .font(.watch(.caption2))
                            .foregroundStyle(WatchColor.tertiary)
                    }
                    if day.id == selectedID {
                        Circle()
                            .fill(WatchColor.accent)
                            .frame(width: 6, height: 6)
                    }
                }
            }
        }
        .navigationTitle("Plan-Tag")
    }
}

// MARK: - Woche (Wahl D: Serie groß, darunter Balken je Baustein aus C)

struct WatchWeekPage: View {
    let week: WatchDashboard.Week?

    var body: some View {
        if let week = week?.current(at: .now) {
            content(week)
        } else {
            WaitingForPhone()
        }
    }

    private func content(_ week: WatchDashboard.Week) -> some View {
        VStack(spacing: 4) {
            VStack(spacing: 0) {
                Image(systemName: "flame.fill")
                    .font(.title3)
                    .foregroundStyle(WatchColor.streak)
                    .watchGlow(WatchColor.streak)
                Text("\(week.streakWeeks)")
                    .font(.watch(size: 40, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(week.streakWeeks == 1 ? "Woche Serie" : "Wochen Serie")
                    .font(.watch(.caption2))
                    .foregroundStyle(WatchColor.secondary)
            }
            .accessibilityElement(children: .combine)
            ForEach(week.parts.prefix(3)) { part in
                VStack(spacing: 2) {
                    HStack {
                        Text(part.name)
                            .foregroundStyle(part.isGym ? Color.white : WatchColor.part(key: part.key))
                        Spacer()
                        Text("\(min(part.done, part.target))/\(part.target)")
                            .font(.watch(.caption, weight: .bold))
                            .monospacedDigit()
                    }
                    .font(.watch(.caption))
                    WatchSegmentBar(
                        filled: part.done,
                        total: part.target,
                        color: week.isReached ? WatchColor.success : WatchColor.part(key: part.key),
                        height: 5
                    )
                }
            }
        }
        .navigationTitle("Woche")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Gym (Wahl A: Tagesverlauf)

struct WatchGymPage: View {
    let gym: WatchDashboard.Gym?
    @State private var occupancy: GymWeekOccupancy?
    /// Studio, zu dem `occupancy` gehört: Nach einem Wechsel keine Balken des alten zeigen.
    @State private var occupancyClubID: String?

    var body: some View {
        Group {
            if let gym, !gym.showsOccupancy, gym.hours.isEmpty {
                Text("Gym-Auslastung ist am iPhone aus.")
                    .font(.watch(.footnote))
                    .foregroundStyle(WatchColor.secondary)
                    .multilineTextAlignment(.center)
            } else if gym == nil {
                WaitingForPhone()
            } else {
                // Auslastung am iPhone aus: auch keine zuvor geladenen Balken mehr zeigen.
                WatchGymStatusView(status: WatchGymStatus(occupancy: gym?.showsOccupancy == true ? occupancy : nil, gym: gym))
            }
        }
        .navigationTitle("Gym")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(gym?.clubID ?? "")-\(gym?.showsOccupancy == true)") {
            guard let gym, gym.showsOccupancy else { return }
            let loaded = await WatchOccupancyLoader.load(clubID: gym.clubID)
            if let loaded {
                occupancy = loaded
            } else if occupancyClubID != gym.clubID {
                occupancy = nil
            }
            occupancyClubID = gym.clubID
        }
    }
}

struct WatchGymStatusView: View {
    let status: WatchGymStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(status.title)
                .font(.watch(size: 22, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !status.subtitle.isEmpty {
                Text(status.subtitle)
                    .font(.watch(.caption2))
                    .foregroundStyle(WatchColor.secondary)
            }
            if let notice = status.notice {
                Text(notice)
                    .font(.watch(.caption2, weight: .medium))
                    .foregroundStyle(WatchColor.streak)
                    .lineLimit(2)
            }
            Spacer(minLength: 6)
            OccupancyBars(bars: status.bars)
                .frame(height: 50)
            HStack {
                if let first = status.firstHour { Text("\(first)") }
                Spacer()
                if let last = status.lastHour { Text("\(last)") }
            }
            .font(.watch(.caption2))
            .foregroundStyle(WatchColor.tertiary)
            if let footnote = status.footnote {
                Text(footnote)
                    .font(.watch(.caption2))
                    .foregroundStyle(WatchColor.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Letztes Training (Wahl A, Tipp = Vergleich je Übung aus D)

struct WatchLastWorkoutPage: View {
    let workout: WatchDashboard.LastWorkout?

    var body: some View {
        if let workout {
            NavigationLink {
                WatchWorkoutComparison(workout: workout)
            } label: {
                WatchLastWorkoutSummary(workout: workout)
            }
            .buttonStyle(.plain)
            .navigationTitle("Zuletzt")
            .navigationBarTitleDisplayMode(.inline)
        } else {
            Text("Noch kein Training")
                .font(.watch(.footnote))
                .foregroundStyle(WatchColor.secondary)
        }
    }
}

private struct WatchLastWorkoutSummary: View {
    let workout: WatchDashboard.LastWorkout

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ScoreRing(score: workout.score)
                    .frame(width: 58, height: 58)
                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.title)
                        .font(.watch(.headline, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(WatchDates.relativeDay(workout.startedAt)) · \(workout.minutes) Min")
                        .font(.watch(.caption2))
                        .foregroundStyle(WatchColor.tertiary)
                    if let score = workout.score {
                        Text(WatchDates.rating(for: score))
                            .font(.watch(.caption2, weight: .medium))
                            .foregroundStyle(WatchColor.success)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack {
                Stat(value: "\(workout.sets)", label: "Sätze")
                Spacer()
                Stat(value: WatchDates.volume(workout.volume), label: "Volumen")
                Spacer()
                Stat(value: "\(workout.records.count)", label: "Rekorde", color: workout.records.isEmpty ? .white : WatchColor.record)
            }
            HStack(spacing: 3) {
                Text("Je Übung")
                Image(systemName: "chevron.right")
            }
            .font(.watch(.caption2))
            .foregroundStyle(WatchColor.tertiary)
        }
    }

    private struct Stat: View {
        let value: String
        let label: LocalizedStringKey
        var color: Color = .white

        var body: some View {
            VStack(spacing: 0) {
                Text(value)
                    .font(.watch(.headline, weight: .bold))
                    .foregroundStyle(color)
                    .monospacedDigit()
                Text(label)
                    .font(.watch(.caption2))
                    .foregroundStyle(WatchColor.tertiary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Score als grüner Ring mit Zahl in der Mitte.
struct ScoreRing: View {
    let score: Int?

    var body: some View {
        ZStack {
            Circle().stroke(WatchColor.tile, lineWidth: 6)
            Circle()
                .trim(from: 0, to: CGFloat(score ?? 0) / 100)
                .stroke(WatchColor.success, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .watchGlow(WatchColor.success, radius: 4)
            Text(score.map(String.init) ?? "–")
                .font(.watch(size: 20, weight: .bold))
                .monospacedDigit()
        }
        .accessibilityElement()
        .accessibilityLabel(Text(score.map { "Score \($0)" } ?? "Kein Score"))
    }
}

/// Nach dem Tipp: Rekorde und jede Übung mit bestem Satz und Pfeil gegen die letzte gleiche Einheit.
private struct WatchWorkoutComparison: View {
    let workout: WatchDashboard.LastWorkout

    var body: some View {
        List {
            if !workout.records.isEmpty {
                Section {
                    ForEach(Array(workout.records.enumerated()), id: \.offset) { _, record in
                        HStack {
                            Text(record.exercise).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(record.value)
                                .font(.watch(.caption, weight: .bold))
                                .foregroundStyle(WatchColor.record)
                        }
                        .font(.watch(.caption))
                    }
                } header: {
                    Text("Rekorde").watchCaption(WatchColor.record)
                }
            }
            Section {
                ForEach(Array(workout.exercises.enumerated()), id: \.offset) { _, item in
                    HStack(spacing: 6) {
                        Text(item.exercise).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(item.best)
                            .foregroundStyle(WatchColor.tertiary)
                            .monospacedDigit()
                        TrendMark(trend: item.trend)
                    }
                    .font(.watch(.caption))
                }
            } header: {
                if let date = workout.comparedTo {
                    Text("vs. \(date.formatted(.dateTime.day().month(.twoDigits)))").watchCaption()
                } else {
                    Text("Je Übung").watchCaption()
                }
            } footer: {
                Text(summary)
                    .font(.watch(.caption2))
                    .foregroundStyle(WatchColor.tertiary)
            }
        }
        .navigationTitle(workout.title)
    }

    private var summary: String {
        let better = workout.exercises.count { $0.trend == .better }
        let same = workout.exercises.count { $0.trend == .same }
        let worse = workout.exercises.count { $0.trend == .worse }
        return String(localized: "\(better) besser · \(same) gleich · \(worse) schwächer")
    }
}

private struct TrendMark: View {
    let trend: WatchDashboard.Comparison.Trend

    var body: some View {
        Group {
            switch trend {
            case .better: Image(systemName: "arrowtriangle.up.fill").foregroundStyle(WatchColor.success)
            case .same: Text(verbatim: "=").foregroundStyle(WatchColor.secondary)
            case .worse: Image(systemName: "arrowtriangle.down.fill").foregroundStyle(WatchColor.accent)
            case .new: Image(systemName: "sparkle").foregroundStyle(WatchColor.tertiary)
            }
        }
        .font(.caption2)
        .frame(width: 12)
        .accessibilityLabel(Text(label))
    }

    private var label: String {
        switch trend {
        case .better: String(localized: "besser")
        case .same: String(localized: "gleich")
        case .worse: String(localized: "schwächer")
        case .new: String(localized: "neu")
        }
    }
}

/// Texte für Datum, Bewertung und Volumen.
enum WatchDates {
    static func relativeDay(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return String(localized: "heute") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "gestern")
        }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.twoDigits))
    }

    /// Wie `WorkoutDetailSections.rating` am iPhone.
    static func rating(for score: Int) -> String {
        switch score {
        case 80...: String(localized: "Starke Einheit")
        case 60..<80: String(localized: "Solide Einheit")
        default: String(localized: "Lockere Einheit")
        }
    }

    /// „6,2 t“ ab einer Tonne, sonst „850 kg“.
    static func volume(_ kilograms: Double) -> String {
        if kilograms.rounded() >= 1_000 {
            return (kilograms / 1_000).formatted(.number.precision(.fractionLength(1))) + " t"
        }
        return kilograms.formatted(.number.precision(.fractionLength(0))) + " kg"
    }
}
