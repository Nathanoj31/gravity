import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Alles, was eine Seite des Wochen-Rückblicks zum Zeichnen braucht.
struct WeekStoryContext {
    let review: WeekInReview
    let theme: StoryTheme
    let isActive: Bool
}

/// Inhalt einer Seite. Farbfläche, Formen und Abstände setzt der `StoryPager`.
struct WeekStoryPageView: View {
    let page: WeekStoryPage
    let context: WeekStoryContext
    var onReplay: () -> Void = {}
    var onClose: () -> Void = {}

    var body: some View {
        switch page {
        case .intro: WeekIntroPage(context: context)
        case .days: WeekDaysPage(context: context)
        case .volume: WeekVolumePage(context: context)
        case .records: WeekRecordsPage(context: context)
        case .muscle: WeekMusclePage(context: context)
        case .exercise: WeekExercisePage(context: context)
        case .cardio: WeekCardioPage(context: context)
        case .streak: WeekStreakPage(context: context)
        case .summary: WeekSummaryPage(context: context, onReplay: onReplay, onClose: onClose)
        }
    }
}

// MARK: - Auftakt und Tage

struct WeekIntroPage: View {
    let context: WeekStoryContext

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            Spacer()
            GravityLogo(color: context.theme.ink)
                .frame(width: 96, height: 96)
                .rotationEffect(.degrees(context.isActive ? 0 : -40))
                .scaleEffect(context.isActive ? 1 : 0.6)
                .animation(.spring(duration: 1.1, bounce: 0.35), value: context.isActive)
            StoryEyebrow(text: "Deine Woche", isActive: context.isActive)
            Text(WeekStoryText.weekTitle(context.review))
                .font(StoryFont.giant)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .storyReveal(context.isActive, delay: 0.15)
            Text(WeekStoryText.dateRange(context.review))
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text("Bestleistungen, Volumen und dein Muskel der Woche.")
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.45)
            Spacer()
            HStack(spacing: GravitySpacing.xSmall) {
                Image(systemName: "chevron.up")
                    .symbolEffect(.pulse, options: .repeating, isActive: context.isActive)
                Text("Nach oben wischen")
            }
            .font(.gravity(.subheadline, weight: .bold))
            .opacity(0.8)
            .frame(maxWidth: .infinity)
            .storyReveal(context.isActive, delay: 0.9)
        }
    }
}

struct WeekDaysPage: View {
    let context: WeekStoryContext

    var body: some View {
        let review = context.review
        let stats = review.stats
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            StoryEyebrow(text: "So oft warst du da", isActive: context.isActive)
            StoryNumber(value: Double(stats.trainingDays), isActive: context.isActive)
                .font(StoryFont.giant)
                .lineLimit(1)
            Text(stats.trainingDays == 1 ? "Trainingstag" : "Trainingstage")
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text(WeekStoryText.goal(review))
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.55)
            Spacer(minLength: GravitySpacing.medium)
            StoryColumns(
                values: review.dailyWorkouts,
                labels: WeekStoryText.weekdayShort,
                highlight: nil,
                theme: context.theme,
                isActive: context.isActive,
                height: 90
            )
            VStack(spacing: 0) {
                StoryFactRow(
                    title: "Trainings",
                    value: "\(stats.workouts)",
                    theme: context.theme
                )
                StoryFactRow(
                    title: "Zeit im Gym",
                    value: GravityFormat.duration(stats.duration),
                    detail: WeekStoryText.change(review.durationChange, noun: "Zeit"),
                    theme: context.theme
                )
                if let longest = review.longestSession, stats.workouts > 1 {
                    StoryFactRow(
                        title: "Längstes Training",
                        value: GravityFormat.duration(longest.duration),
                        detail: [longest.title, GravityFormat.day(longest.date)].compactMap { $0 }.joined(separator: " · "),
                        theme: context.theme
                    )
                }
            }
            .storyReveal(context.isActive, delay: 0.8)
        }
    }
}

// MARK: - Volumen und Bestleistungen

struct WeekVolumePage: View {
    let context: WeekStoryContext

    var body: some View {
        let review = context.review
        let number = WeekStoryText.volumeNumber(review.stats.volume)
        let comparison = StoryComparison.volume(review.stats.volume)
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            StoryEyebrow(text: "Bewegtes Gewicht", isActive: context.isActive)
            StoryNumber(value: number.value, fractionDigits: number.fractionDigits, isActive: context.isActive)
                .font(StoryFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            Text(number.unit)
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text("So schwer wie \(GravityFormat.number(comparison.count, maxFractionDigits: 1)) \(comparison.name).")
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.55)
            StoryEmojiPile(emoji: comparison.emoji, count: Int(comparison.count.rounded()), isActive: context.isActive)
            Spacer(minLength: GravitySpacing.small)
            VStack(spacing: 0) {
                if let change = WeekStoryText.change(review.volumeChange, noun: "Volumen") {
                    Text(change)
                        .font(StoryFont.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, GravitySpacing.small)
                }
                StoryFactRow(
                    title: "Arbeitssätze",
                    value: "\(review.stats.workingSets)",
                    theme: context.theme
                )
            }
            .storyReveal(context.isActive, delay: 1.0)
        }
    }
}

struct WeekRecordsPage: View {
    let context: WeekStoryContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            if review.records.isEmpty, let lift = review.heaviestLift {
                heaviestLift(lift)
            } else {
                records(review.records)
            }
        }
    }

    @ViewBuilder
    private func records(_ records: [WeekInReview.Record]) -> some View {
        Image(systemName: "trophy.fill")
            .font(.gravity(size: 64, weight: .bold))
            .symbolEffect(.bounce, value: context.isActive)
            .storyReveal(context.isActive)
        StoryEyebrow(text: "Neue Bestleistungen", isActive: context.isActive)
        StoryNumber(value: Double(records.count), isActive: context.isActive)
            .font(StoryFont.giant)
            .lineLimit(1)
        Text(records.count == 1 ? "Übung mit Rekord" : "Übungen mit Rekord")
            .font(StoryFont.title)
            .storyReveal(context.isActive, delay: 0.3)
        Spacer(minLength: GravitySpacing.small)
        VStack(spacing: 0) {
            ForEach(Array(records.prefix(4).enumerated()), id: \.offset) { index, record in
                StoryFactRow(
                    title: record.exercise,
                    value: WeekStoryText.recordValue(record),
                    detail: record.kinds.prefix(2).map(WeekStoryText.recordKind).joined(separator: " · "),
                    theme: context.theme
                )
                .storyReveal(context.isActive, delay: 0.5 + Double(index) * 0.15)
            }
            if records.count > 4 {
                Text("und \(GravityFormat.count(records.count - 4, "weitere Übung", "weitere Übungen"))")
                    .font(StoryFont.body)
                    .opacity(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, GravitySpacing.small)
                    .storyReveal(context.isActive, delay: 1.2)
            }
        }
    }

    /// Ohne Bestleistung: der schwerste Satz der Woche.
    @ViewBuilder
    private func heaviestLift(_ lift: YearInReview.LiftHighlight) -> some View {
        Spacer()
        StoryEyebrow(text: "Schwerster Satz", isActive: context.isActive)
        Text(GravityFormat.weight(lift.weight))
            .font(StoryFont.huge)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .storyReveal(context.isActive, delay: 0.15)
        Text("\(lift.exercise) · \(GravityFormat.count(lift.reps, "Wdh.", "Wdh."))")
            .font(StoryFont.title)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .storyReveal(context.isActive, delay: 0.3)
        Text("Diese Woche ohne neuen Rekord. Die Basis für den nächsten steht.")
            .font(StoryFont.statement)
            .fixedSize(horizontal: false, vertical: true)
            .storyReveal(context.isActive, delay: 0.55)
        Spacer()
    }
}

// MARK: - Muskel und Übung der Woche

struct WeekMusclePage: View {
    let context: WeekStoryContext

    var body: some View {
        let review = context.review
        if let top = review.topMuscles.first {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                StoryEyebrow(text: "Muskel der Woche", isActive: context.isActive)
                Text(top.muscle.displayName)
                    .font(StoryFont.huge)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .storyReveal(context.isActive, delay: 0.15)
                Text(statement(top, change: review.topMuscleSetChange))
                    .font(StoryFont.statement)
                    .fixedSize(horizontal: false, vertical: true)
                    .storyReveal(context.isActive, delay: 0.35)
                HStack(alignment: .center, spacing: GravitySpacing.medium) {
                    MuscleBodyView(facing: top.muscle.visibleSide, isInteractive: false) { muscle in
                        color(for: muscle, in: review.topMuscles)
                    }
                    .frame(width: 130)
                    .scaleEffect(context.isActive ? 1 : 0.8)
                    .opacity(context.isActive ? 1 : 0)
                    .animation(.spring(duration: 0.9, bounce: 0.3).delay(0.4), value: context.isActive)
                    VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                        let maximum = top.share
                        ForEach(Array(review.topMuscles.prefix(4).enumerated()), id: \.offset) { index, muscle in
                            StoryShareBar(
                                title: muscle.muscle.displayName,
                                share: muscle.share,
                                relative: maximum > 0 ? muscle.share / maximum : 0,
                                theme: context.theme,
                                isActive: context.isActive,
                                delay: 0.6 + Double(index) * 0.12
                            )
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private func statement(_ top: YearInReview.MuscleHighlight, change: Double?) -> String {
        let sets = Int(top.sets.rounded())
        var text = "\(GravityFormat.count(sets, "Satz", "Sätze")), \(WeekStoryText.percent(top.share)) deines Trainings."
        if let change, change.rounded() != 0 {
            let difference = Int(abs(change).rounded())
            text += change > 0 ? " \(difference) mehr als letzte Woche." : " \(difference) weniger als letzte Woche."
        }
        return text
    }

    /// Muskel der Woche voll, weitere Top-Muskeln nach Anteil abgestuft, der Rest blass.
    private func color(for muscle: MuscleGroup, in top: [YearInReview.MuscleHighlight]) -> Color {
        guard let index = top.firstIndex(where: { $0.muscle == muscle }) else {
            return context.theme.ink.opacity(0.18)
        }
        return context.theme.ink.opacity(index == 0 ? 1 : max(0.75 - Double(index) * 0.12, 0.35))
    }
}

struct WeekExercisePage: View {
    let context: WeekStoryContext

    var body: some View {
        let review = context.review
        if let exercise = review.topExercise {
            VStack(alignment: .leading, spacing: GravitySpacing.small) {
                Spacer()
                StoryEyebrow(text: "Übung der Woche", isActive: context.isActive)
                Text(exercise.name)
                    .font(StoryFont.huge)
                    .lineLimit(3)
                    .minimumScaleFactor(0.45)
                    .storyReveal(context.isActive, delay: 0.15)
                Text("Hier hast du am meisten Gewicht bewegt.")
                    .font(StoryFont.statement)
                    .fixedSize(horizontal: false, vertical: true)
                    .storyReveal(context.isActive, delay: 0.35)
                Spacer(minLength: GravitySpacing.medium)
                VStack(spacing: 0) {
                    StoryFactRow(title: "Volumen", value: GravityFormat.volume(exercise.volume), theme: context.theme)
                    StoryFactRow(
                        title: "Sätze",
                        value: "\(exercise.sets)",
                        detail: exercise.sessions > 1 ? GravityFormat.count(exercise.sessions, "Training", "Trainings") : nil,
                        theme: context.theme
                    )
                    if let lift = review.heaviestLift {
                        StoryFactRow(
                            title: "Schwerster Satz",
                            value: "\(GravityFormat.weight(lift.weight)) × \(lift.reps)",
                            detail: lift.exercise,
                            theme: context.theme
                        )
                    }
                }
                .storyReveal(context.isActive, delay: 0.6)
            }
        }
    }
}

// MARK: - Cardio und Serie

struct WeekCardioPage: View {
    let context: WeekStoryContext

    var body: some View {
        let review = context.review
        let unit = GravityUnits.distance
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Spacer()
            Image(systemName: "figure.run")
                .font(.gravity(size: 80, weight: .bold))
                .storyReveal(context.isActive)
            StoryEyebrow(text: "Cardio", isActive: context.isActive)
            StoryNumber(value: review.cardioMeters / unit.meters, fractionDigits: 1, isActive: context.isActive)
                .font(StoryFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(unit.symbol)
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            if review.cardioSeconds > 0 {
                Text("In \(GravityFormat.duration(review.cardioSeconds)) Bewegung.")
                    .font(StoryFont.statement)
                    .storyReveal(context.isActive, delay: 0.55)
            }
            Spacer()
        }
    }
}

struct WeekStreakPage: View {
    let context: WeekStoryContext

    var body: some View {
        let weeks = context.review.streakWeeks
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Spacer()
            Image(systemName: "flame.fill")
                .font(.gravity(size: 96, weight: .bold))
                .symbolEffect(.breathe, options: .repeating, isActive: context.isActive)
                .storyReveal(context.isActive)
            StoryEyebrow(text: "Deine Serie", isActive: context.isActive)
            StoryNumber(value: Double(weeks), isActive: context.isActive)
                .font(StoryFont.giant)
            Text("Wochen am Stück")
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text("Jede Woche \(GravityFormat.count(context.review.weeklyTarget, "Trainingstag", "Trainingstage")). Halt die Serie am Leben.")
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.55)
            Spacer()
        }
    }
}
