import Analytics
import DesignSystem
import Domain
import SwiftUI

/// Alles, was eine Seite zum Zeichnen braucht.
struct WrappedContext {
    let review: YearInReview
    let theme: WrappedTheme
    let isActive: Bool
    let weeklyTarget: Int
}

/// Eine Vollbild-Seite: kräftige Farbfläche, Formen im Hintergrund, Inhalt der Seite darüber.
struct WrappedPageView: View {
    let page: WrappedPage
    let context: WrappedContext
    var onReplay: () -> Void = {}
    var onClose: () -> Void = {}

    var body: some View {
        ZStack {
            WrappedBackdrop(
                theme: context.theme,
                seed: WrappedPage.allCases.firstIndex(of: page) ?? 0,
                isActive: context.isActive
            )
            content
                .foregroundStyle(context.theme.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 112)
                .padding(.bottom, 48)
        }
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
            WrappedEyebrow(text: "Gravity Wrapped", isActive: context.isActive)
            Text(String(context.review.year))
                .font(WrappedFont.giant)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .wrappedReveal(context.isActive, delay: 0.15)
            Text("Dein Trainingsjahr in Zahlen, Rekorden und Gewohnheiten.")
                .font(WrappedFont.statement)
                .wrappedReveal(context.isActive, delay: 0.35)
            Spacer()
            HStack(spacing: GravitySpacing.xSmall) {
                Image(systemName: "chevron.up")
                    .symbolEffect(.pulse, options: .repeating, isActive: context.isActive)
                Text("Nach oben wischen")
            }
            .font(.subheadline.weight(.bold))
            .opacity(0.8)
            .frame(maxWidth: .infinity)
            .wrappedReveal(context.isActive, delay: 0.9)
        }
    }
}

struct WrappedWorkoutsPage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            WrappedEyebrow(text: "So oft warst du da", isActive: context.isActive)
            WrappedNumber(value: Double(review.workouts), isActive: context.isActive)
                .font(WrappedFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(review.workouts == 1 ? "Training" : "Trainings")
                .font(WrappedFont.title)
                .wrappedReveal(context.isActive, delay: 0.3)
            Text(statement(review))
                .font(WrappedFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .wrappedReveal(context.isActive, delay: 0.55)
            Spacer(minLength: GravitySpacing.medium)
            if let month = review.busiestMonth {
                Text("Stärkster Monat: \(WrappedText.monthName(month))")
                    .font(WrappedFont.body)
                    .wrappedReveal(context.isActive, delay: 0.7)
            }
            WrappedColumns(
                values: review.monthlyWorkouts,
                labels: WrappedText.monthShort,
                highlight: review.busiestMonth.map { $0 - 1 },
                theme: context.theme,
                isActive: context.isActive
            )
        }
    }

    private func statement(_ review: YearInReview) -> String {
        let perWeek = GravityFormat.number(WrappedText.daysPerWeek(review), maxFractionDigits: 1)
        var text = "An \(GravityFormat.count(review.trainingDays, "Tag", "Tagen")), im Schnitt \(perWeek) pro Woche."
        if let change = review.changeToPreviousYear {
            let direction = change >= 0 ? "mehr" : "weniger"
            text += " \(WrappedText.percent(abs(change))) \(direction) als \(String(review.year - 1))."
        }
        return text
    }
}

struct WrappedTimePage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            WrappedEyebrow(text: "Zeit unter der Hantel", isActive: context.isActive)
            WrappedNumber(value: review.hours.rounded(), isActive: context.isActive)
                .font(WrappedFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(review.hours.rounded() == 1 ? "Stunde" : "Stunden")
                .font(WrappedFont.title)
                .wrappedReveal(context.isActive, delay: 0.3)
            Text(daysText(review.hours))
                .font(WrappedFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .wrappedReveal(context.isActive, delay: 0.55)
            Spacer(minLength: GravitySpacing.medium)
            VStack(spacing: 0) {
                WrappedFactRow(title: "Ø pro Training", value: GravityFormat.duration(review.averageDuration), theme: context.theme)
                WrappedFactRow(
                    title: "Arbeitssätze",
                    value: GravityFormat.number(Double(review.workingSets), maxFractionDigits: 0),
                    theme: context.theme
                )
                if let longest = review.longestSession {
                    WrappedFactRow(
                        title: "Längstes Training",
                        value: GravityFormat.duration(longest.duration),
                        detail: [longest.title, GravityFormat.day(longest.date)].compactMap { $0 }.joined(separator: " · "),
                        theme: context.theme
                    )
                }
            }
            .wrappedReveal(context.isActive, delay: 0.8)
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
        let comparison = WrappedText.volumeComparison(review.volume)
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            WrappedEyebrow(text: "Bewegtes Gewicht", isActive: context.isActive)
            WrappedNumber(
                value: isMetric ? review.volume / 1_000 : unit.value(fromKilograms: review.volume).rounded(),
                fractionDigits: isMetric ? 1 : 0,
                isActive: context.isActive
            )
            .font(WrappedFont.giant)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            Text(isMetric ? "Tonnen" : unit.symbol)
                .font(WrappedFont.title)
                .wrappedReveal(context.isActive, delay: 0.3)
            Text("So schwer wie \(GravityFormat.number(comparison.count, maxFractionDigits: 1)) \(comparison.name).")
                .font(WrappedFont.statement)
                .wrappedReveal(context.isActive, delay: 0.55)
            WrappedEmojiPile(emoji: comparison.emoji, count: Int(comparison.count.rounded()), isActive: context.isActive)
            Spacer(minLength: GravitySpacing.small)
            if let biggest = review.biggestSession {
                WrappedFactRow(
                    title: "Größtes Training",
                    value: GravityFormat.volume(biggest.volume),
                    detail: [biggest.title, GravityFormat.day(biggest.date)].compactMap { $0 }.joined(separator: " · "),
                    theme: context.theme
                )
                .wrappedReveal(context.isActive, delay: 1.1)
            }
        }
    }
}

/// Vergleichsobjekte, die nacheinander aufploppen (höchstens 24).
struct WrappedEmojiPile: View {
    let emoji: String
    let count: Int
    let isActive: Bool

    var body: some View {
        let shown = min(max(count, 1), 24)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8), alignment: .leading, spacing: 4) {
            ForEach(0..<shown, id: \.self) { index in
                Text(emoji)
                    .font(.system(size: 30))
                    .scaleEffect(isActive ? 1 : 0.2)
                    .opacity(isActive ? 1 : 0)
                    .animation(.spring(duration: 0.5, bounce: 0.5).delay(0.7 + Double(index) * 0.04), value: isActive)
            }
        }
        .accessibilityHidden(true)
    }
}

struct WrappedStreakPage: View {
    let context: WrappedContext

    var body: some View {
        let weeks = context.review.longestStreakWeeks
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Spacer()
            Image(systemName: "flame.fill")
                .font(.system(size: 96, weight: .bold))
                .symbolEffect(.breathe, options: .repeating, isActive: context.isActive)
                .wrappedReveal(context.isActive)
            WrappedEyebrow(text: "Längste Serie", isActive: context.isActive)
            WrappedNumber(value: Double(weeks), isActive: context.isActive)
                .font(WrappedFont.giant)
            Text(weeks == 1 ? "Woche am Stück" : "Wochen am Stück")
                .font(WrappedFont.title)
                .wrappedReveal(context.isActive, delay: 0.3)
            Text("Jede Woche \(GravityFormat.count(context.weeklyTarget, "Trainingstag", "Trainingstage")), ohne eine Lücke.")
                .font(WrappedFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .wrappedReveal(context.isActive, delay: 0.55)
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
                .font(.system(size: 80, weight: .bold))
                .wrappedReveal(context.isActive)
            WrappedEyebrow(text: "Cardio", isActive: context.isActive)
            WrappedNumber(value: meters / unit.meters, fractionDigits: 1, isActive: context.isActive)
                .font(WrappedFont.giant)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(unit.symbol)
                .font(WrappedFont.title)
                .wrappedReveal(context.isActive, delay: 0.3)
            Text(WrappedText.distanceComparison(meters))
                .font(WrappedFont.statement)
                .wrappedReveal(context.isActive, delay: 0.55)
            Spacer()
        }
    }
}
