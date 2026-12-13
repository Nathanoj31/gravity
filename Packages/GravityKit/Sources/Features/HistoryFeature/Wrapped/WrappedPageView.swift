import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Alles, was eine Seite zum Zeichnen braucht.
struct WrappedContext {
    let review: YearInReview
    let theme: StoryTheme
    let isActive: Bool
    let weeklyTarget: Int
}

/// Inhalt einer Vollbild-Seite. Farbfläche, Formen und Abstände setzt der `StoryPager`.
struct WrappedPageView: View {
    let page: WrappedPage
    let context: WrappedContext
    var onReplay: () -> Void = {}
    var onClose: () -> Void = {}

    var body: some View {
        content
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .intro: WrappedIntroPage(context: context)
        case .workouts: WrappedWorkoutsPage(context: context)
        case .time: WrappedTimePage(context: context)
        case .volume: WrappedVolumePage(context: context)
        case .topExercises: WrappedTopExercisesPage(context: context)
        case .muscles: WrappedMusclesPage(context: context)
        case .strength: WrappedStrengthPage(context: context)
        case .rhythm: WrappedRhythmPage(context: context)
        case .streak: WrappedStreakPage(context: context)
        case .cardio: WrappedCardioPage(context: context)
        case .persona: WrappedPersonaPage(context: context)
        case .summary: WrappedSummaryPage(context: context, onReplay: onReplay, onClose: onClose)
        }
    }
}

// MARK: - Zahlen-Seiten

struct WrappedIntroPage: View {
    let context: WrappedContext

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            Spacer()
            GravityLogo(color: context.theme.ink)
                .frame(width: 112, height: 112)
                .rotationEffect(.degrees(context.isActive ? 0 : -40))
                .scaleEffect(context.isActive ? 1 : 0.6)
                .animation(.spring(duration: 1.1, bounce: 0.35), value: context.isActive)
            StoryEyebrow(text: "Gravity Wrapped", isActive: context.isActive)
            Text(context.review.month.map { WrappedText.monthName($0) } ?? String(context.review.year))
                .font(StoryFont.giant)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .storyReveal(context.isActive, delay: 0.15)
            Text(context.review.isMonth
                ? "Dein Trainingsmonat \(String(context.review.year)) in Zahlen, Rekorden und Gewohnheiten."
                : "Dein Trainingsjahr in Zahlen, Rekorden und Gewohnheiten.")
                .font(StoryFont.statement)
                .storyReveal(context.isActive, delay: 0.35)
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

struct WrappedWorkoutsPage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            StoryEyebrow(text: "So oft warst du da", isActive: context.isActive)
            StoryNumber(value: Double(review.workouts), isActive: context.isActive)
                .font(StoryFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(review.workouts == 1 ? "Training" : "Trainings")
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text(statement(review))
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.55)
            Spacer(minLength: GravitySpacing.medium)
            if review.isMonth {
                // Im Monat: Trainings je Wochentag statt je Monat.
                if let weekday = review.favoriteWeekday {
                    Text("Stärkster Tag: \(WrappedText.weekdayName(weekday))")
                        .font(StoryFont.body)
                        .storyReveal(context.isActive, delay: 0.7)
                }
                StoryColumns(
                    values: review.weekdayWorkouts,
                    labels: WrappedText.weekdayShort,
                    highlight: review.favoriteWeekday.map { $0 - 1 },
                    theme: context.theme,
                    isActive: context.isActive
                )
            } else {
                if let month = review.busiestMonth {
                    Text("Stärkster Monat: \(WrappedText.monthName(month))")
                        .font(StoryFont.body)
                        .storyReveal(context.isActive, delay: 0.7)
                }
                StoryColumns(
                    values: review.monthlyWorkouts,
                    labels: WrappedText.monthShort,
                    highlight: review.busiestMonth.map { $0 - 1 },
                    theme: context.theme,
                    isActive: context.isActive
                )
            }
        }
    }

    private func statement(_ review: YearInReview) -> String {
        let perWeek = GravityFormat.number(WrappedText.daysPerWeek(review), maxFractionDigits: 1)
        var text = "An \(GravityFormat.count(review.trainingDays, "Tag", "Tagen")), im Schnitt \(perWeek) pro Woche."
        if let change = review.changeToPreviousYear {
            let direction = change >= 0 ? "mehr" : "weniger"
            text += " \(WrappedText.percent(abs(change))) \(direction) als \(WrappedText.previousPeriod(review))."
        }
        return text
    }
}

struct WrappedTimePage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            StoryEyebrow(text: "Zeit unter der Hantel", isActive: context.isActive)
            StoryNumber(value: review.hours.rounded(), isActive: context.isActive)
                .font(StoryFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(review.hours.rounded() == 1 ? "Stunde" : "Stunden")
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text(daysText(review.hours))
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.55)
            Spacer(minLength: GravitySpacing.medium)
            VStack(spacing: 0) {
                StoryFactRow(title: "Ø pro Training", value: GravityFormat.duration(review.averageDuration), theme: context.theme)
                StoryFactRow(
                    title: "Arbeitssätze",
                    value: GravityFormat.number(Double(review.workingSets), maxFractionDigits: 0),
                    theme: context.theme
                )
                if let longest = review.longestSession {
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

    private func daysText(_ hours: Double) -> String {
        let days = hours / 24
        if days >= 1 {
            return "Das sind \(GravityFormat.number(days, maxFractionDigits: 1)) volle Tage, nur fürs Training."
        }
        return "Das sind \(GravityFormat.number(hours * 60, maxFractionDigits: 0)) Minuten, die nur dir gehört haben."
    }
}

struct WrappedVolumePage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        let unit = GravityUnits.weight
        let isMetric = unit == .kilograms
        let comparison = StoryComparison.volume(review.volume)
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            StoryEyebrow(text: "Bewegtes Gewicht", isActive: context.isActive)
            StoryNumber(
                value: isMetric ? review.volume / 1_000 : (review.volume * unit.perKilogram).rounded(),
                fractionDigits: isMetric ? 1 : 0,
                isActive: context.isActive
            )
            .font(StoryFont.giant)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            Text(isMetric ? "Tonnen" : unit.symbol)
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text("So schwer wie \(GravityFormat.number(comparison.count, maxFractionDigits: 1)) \(comparison.name).")
                .font(StoryFont.statement)
                .storyReveal(context.isActive, delay: 0.55)
            StoryEmojiPile(emoji: comparison.emoji, count: Int(comparison.count.rounded()), isActive: context.isActive)
            Spacer(minLength: GravitySpacing.small)
            if let biggest = review.biggestSession {
                StoryFactRow(
                    title: "Größtes Training",
                    value: GravityFormat.volume(biggest.volume),
                    detail: [biggest.title, GravityFormat.day(biggest.date)].compactMap { $0 }.joined(separator: " · "),
                    theme: context.theme
                )
                .storyReveal(context.isActive, delay: 1.1)
            }
        }
    }
}

struct WrappedStreakPage: View {
    let context: WrappedContext

    var body: some View {
        let weeks = context.review.longestStreakWeeks
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Spacer()
            Image(systemName: "flame.fill")
                .font(.gravity(size: 96, weight: .bold))
                .symbolEffect(.breathe, options: .repeating, isActive: context.isActive)
                .storyReveal(context.isActive)
            StoryEyebrow(text: "Längste Serie", isActive: context.isActive)
            StoryNumber(value: Double(weeks), isActive: context.isActive)
                .font(StoryFont.giant)
            Text(weeks == 1 ? "Woche am Stück" : "Wochen am Stück")
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text("Jede Woche \(GravityFormat.count(context.weeklyTarget, "Trainingstag", "Trainingstage")), ohne eine Lücke.")
                .font(StoryFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .storyReveal(context.isActive, delay: 0.55)
            Spacer()
        }
    }
}

struct WrappedCardioPage: View {
    let context: WrappedContext

    var body: some View {
        let meters = context.review.cardioMeters
        let unit = GravityUnits.distance
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Spacer()
            Image(systemName: "figure.run")
                .font(.gravity(size: 80, weight: .bold))
                .storyReveal(context.isActive)
            StoryEyebrow(text: "Cardio", isActive: context.isActive)
            StoryNumber(value: meters / unit.meters, fractionDigits: 1, isActive: context.isActive)
                .font(StoryFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(unit.symbol)
                .font(StoryFont.title)
                .storyReveal(context.isActive, delay: 0.3)
            Text(WrappedText.distanceComparison(meters))
                .font(StoryFont.statement)
                .storyReveal(context.isActive, delay: 0.55)
            Spacer()
        }
    }
}
