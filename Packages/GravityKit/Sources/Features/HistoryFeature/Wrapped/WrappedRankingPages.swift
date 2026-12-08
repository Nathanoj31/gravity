import Analytics
import DesignSystem
import Domain
import SwiftUI

// MARK: - Ranglisten und Typ

struct WrappedTopExercisesPage: View {
    let context: WrappedContext

    var body: some View {
        let exercises = context.review.topExercises
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            WrappedEyebrow(text: "Deine Top-Übungen", isActive: context.isActive)
            if let first = exercises.first {
                VStack(alignment: .leading, spacing: 4) {
                    Text("#1")
                        .font(WrappedFont.huge)
                    Text(first.name)
                        .font(WrappedFont.title)
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                    Text(detail(first))
                        .font(WrappedFont.body)
                        .opacity(0.75)
                }
                .wrappedReveal(context.isActive, delay: 0.15)
            }
            Spacer(minLength: GravitySpacing.small)
            VStack(spacing: 0) {
                ForEach(Array(exercises.dropFirst().enumerated()), id: \.offset) { index, exercise in
                    row(rank: index + 2, exercise: exercise)
                        .wrappedReveal(context.isActive, delay: 0.5 + Double(index) * 0.15)
                }
            }
        }
    }

    private func row(rank: Int, exercise: YearInReview.ExerciseHighlight) -> some View {
        HStack(spacing: GravitySpacing.medium) {
            Text("\(rank)")
                .font(.system(size: 40, weight: .black).width(.condensed))
                .frame(width: 44, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name)
                    .font(.title3.weight(.heavy))
                    .lineLimit(1)
                Text(detail(exercise))
                    .font(.footnote.weight(.semibold))
                    .opacity(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, GravitySpacing.xSmall)
        .overlay(alignment: .bottom) {
            Rectangle().fill(context.theme.ink.opacity(0.18)).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
    }

    private func detail(_ exercise: YearInReview.ExerciseHighlight) -> String {
        var parts = ["\(exercise.sessions)× trainiert", GravityFormat.count(exercise.sets, "Satz", "Sätze")]
        if let oneRepMax = exercise.bestOneRepMax {
            parts.append("1RM \(GravityFormat.weight(oneRepMax.rounded()))")
        }
        return parts.joined(separator: " · ")
    }
}

struct WrappedMusclesPage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        let maximum = review.topMuscles.first?.share ?? 1
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            WrappedEyebrow(text: "Dein Muskel des Jahres", isActive: context.isActive)
            if let top = review.topMuscles.first {
                Text(top.muscle.displayName)
                    .font(WrappedFont.huge)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
                    .wrappedReveal(context.isActive, delay: 0.15)
                Text("\(GravityFormat.number(top.sets, maxFractionDigits: 0)) Sätze haben ihn getroffen.")
                    .font(WrappedFont.statement)
                    .wrappedReveal(context.isActive, delay: 0.35)
            }
            Spacer(minLength: GravitySpacing.small)
            VStack(spacing: GravitySpacing.medium) {
                ForEach(Array(review.topMuscles.enumerated()), id: \.offset) { index, muscle in
                    WrappedShareBar(
                        title: muscle.muscle.displayName,
                        share: muscle.share,
                        relative: maximum > 0 ? muscle.share / maximum : 0,
                        theme: context.theme,
                        isActive: context.isActive,
                        delay: 0.5 + Double(index) * 0.12
                    )
                }
            }
            Text(regionText(review.regionShares))
                .font(WrappedFont.body)
                .opacity(0.8)
                .wrappedReveal(context.isActive, delay: 1.2)
        }
    }

    private func regionText(_ shares: [BodyRegion: Double]) -> String {
        [(BodyRegion.upperBody, "Oberkörper"), (.lowerBody, "Beine"), (.core, "Rumpf")]
            .map { region, name in "\(name) \(WrappedText.percent(shares[region] ?? 0))" }
            .joined(separator: " · ")
    }
}

struct WrappedStrengthPage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            WrappedEyebrow(text: "Stärker als je zuvor", isActive: context.isActive)
            WrappedNumber(value: Double(review.personalRecords), isActive: context.isActive)
                .font(WrappedFont.giant)
            Text(review.personalRecords == 1 ? "neue Bestleistung" : "neue Bestleistungen")
                .font(WrappedFont.title)
                .wrappedReveal(context.isActive, delay: 0.3)
            Spacer(minLength: GravitySpacing.medium)
            if let lift = review.heaviestLift {
                highlight(
                    title: "Schwerster Satz",
                    value: "\(GravityFormat.weight(lift.weight)) × \(lift.reps)",
                    detail: "\(lift.exercise) · \(GravityFormat.day(lift.date))"
                )
                .wrappedReveal(context.isActive, delay: 0.6)
            }
            if let progress = review.strongestProgress {
                highlight(
                    title: "Größter Sprung",
                    value: WrappedText.percent(progress.gain, signed: true),
                    detail: "\(progress.exercise): 1RM \(GravityFormat.weight(progress.startOneRepMax.rounded()))"
                        + " → \(GravityFormat.weight(progress.bestOneRepMax.rounded()))"
                )
                .wrappedReveal(context.isActive, delay: 0.85)
            }
        }
    }

    private func highlight(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(WrappedFont.eyebrow)
                .opacity(0.7)
            Text(value)
                .font(WrappedFont.title)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(detail)
                .font(WrappedFont.body)
                .opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, GravitySpacing.small)
        .overlay(alignment: .top) {
            Rectangle().fill(context.theme.ink.opacity(0.25)).frame(height: 2)
        }
        .accessibilityElement(children: .combine)
    }
}

struct WrappedRhythmPage: View {
    let context: WrappedContext

    var body: some View {
        let review = context.review
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            WrappedEyebrow(text: "Dein Rhythmus", isActive: context.isActive)
            if let hour = review.favoriteHour {
                HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                    WrappedNumber(value: Double(hour), isActive: context.isActive)
                        .font(WrappedFont.giant)
                    Text("Uhr").font(WrappedFont.title)
                }
                Text(hourText(hour))
                    .font(WrappedFont.statement)
                    .fixedSize(horizontal: false, vertical: true)
                    .wrappedReveal(context.isActive, delay: 0.35)
            }
            Spacer(minLength: GravitySpacing.medium)
            if let weekday = review.favoriteWeekday {
                Text("\(WrappedText.weekdayName(weekday)) ist dein Gym-Tag.")
                    .font(WrappedFont.title)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .wrappedReveal(context.isActive, delay: 0.6)
            }
            WrappedColumns(
                values: review.weekdayWorkouts,
                labels: WrappedText.weekdayShort,
                highlight: review.favoriteWeekday.map { $0 - 1 },
                theme: context.theme,
                isActive: context.isActive,
                height: 120
            )
        }
    }

    private func hourText(_ hour: Int) -> String {
        switch hour {
        case ..<9: "Am liebsten startest du, bevor der Tag richtig anfängt."
        case 9..<14: "Am liebsten trainierst du am Vormittag, wenn das Gym ruhig ist."
        case 14..<20: "Am liebsten trainierst du nach Feierabend."
        default: "Am liebsten trainierst du spät, wenn die anderen schon weg sind."
        }
    }
}

struct WrappedPersonaPage: View {
    let context: WrappedContext

    var body: some View {
        let persona = WrappedText.persona(context.review)
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            Spacer()
            WrappedEyebrow(text: "Dein Gravity-Typ \(String(context.review.year))", isActive: context.isActive)
            Text(persona.emoji)
                .font(.system(size: 120))
                .scaleEffect(context.isActive ? 1 : 0.3)
                .rotationEffect(.degrees(context.isActive ? 0 : -30))
                .animation(.spring(duration: 0.9, bounce: 0.5).delay(0.2), value: context.isActive)
                .accessibilityHidden(true)
            Text(persona.title)
                .font(WrappedFont.huge)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .wrappedReveal(context.isActive, delay: 0.5)
            Text(persona.message)
                .font(WrappedFont.statement)
                .fixedSize(horizontal: false, vertical: true)
                .wrappedReveal(context.isActive, delay: 0.8)
            Spacer()
        }
    }
}
