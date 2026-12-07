import Analytics
import DesignSystem
import InsightsEngine
import Persistence
import SwiftData
import SwiftUI

/// Gravity Wrapped: Jahresrückblick als Karten-Story zum Durchwischen (AN-12).
struct WrappedView: View {
    @Query(GravityQueries.finishedWorkouts) private var workouts: [Workout]
    @AppStorage(AnalyticsSettings.weeklyTargetKey) private var weeklyTarget = AnalyticsSettings.defaultWeeklyTarget
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int

    /// - Parameter year: Jahr, mit dem der Rückblick startet; ohne Angabe das laufende Jahr.
    init(year: Int? = nil) {
        _year = State(initialValue: year ?? Calendar.gravity.component(.year, from: .now))
    }

    var body: some View {
        let analytics = WorkoutAnalytics(workouts: workouts)
        let years = analytics.reviewYears
        ZStack(alignment: .top) {
            GravityColor.background.ignoresSafeArea()
            if let review = analytics.yearInReview(year, weeklyTarget: weeklyTarget) {
                TabView {
                    ForEach(WrappedCard.cards(for: review)) { card in
                        WrappedCardView(card: card)
                            .padding(.horizontal, GravitySpacing.large)
                            .padding(.vertical, 72)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .id(year)
            } else {
                PanelEmptyState(
                    "Noch kein Rückblick",
                    message: String(localized: "Für \(String(year)) gibt es noch keine abgeschlossenen Trainings."),
                    systemImage: "sparkles",
                    tint: GravityColor.highlight,
                    isFramed: false
                )
                .padding(GravitySpacing.screenHorizontal)
                .frame(maxHeight: .infinity)
            }
            header(years: years)
        }
        .onAppear {
            if let latest = years.first, !years.contains(year) { year = latest }
        }
    }

    private func header(years: [Int]) -> some View {
        HStack {
            if years.count > 1 {
                Picker("Jahr", selection: $year) {
                    ForEach(years, id: \.self) { Text(String($0)).tag($0) }
                }
                .pickerStyle(.menu)
            } else {
                Text("Gravity Wrapped \(String(year))").font(.headline)
            }
            Spacer()
            Button("Schließen", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.title3)
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(GravitySpacing.medium)
    }
}

/// Eine Karte der Story.
struct WrappedCard: Identifiable {
    let id: String
    let eyebrow: String
    let value: String
    let caption: String
    let systemImage: String
    let color: Color
    var lines: [String] = []

    static func cards(for review: YearInReview) -> [WrappedCard] {
        overview(review) + exerciseCards(review) + habitCards(review)
    }

    private static func overview(_ review: YearInReview) -> [WrappedCard] {
        [
            WrappedCard(
                id: "intro",
                eyebrow: "Dein Jahr \(String(review.year))",
                value: "\(review.workouts)",
                caption: review.workouts == 1 ? "Training" : "Trainings",
                systemImage: "sparkles",
                color: GravityColor.accent
            ),
            WrappedCard(
                id: "time",
                eyebrow: "Zeit im Gym",
                value: GravityFormat.number(review.hours, maxFractionDigits: 0),
                caption: (review.hours.rounded() == 1 ? "Stunde, " : "Stunden, ")
                    + GravityFormat.count(review.workingSets, "Arbeitssatz", "Arbeitssätze"),
                systemImage: "clock.fill",
                color: GravityColor.cardio
            ),
            WrappedCard(
                id: "volume",
                eyebrow: "Bewegtes Gewicht",
                value: GravityFormat.volume(review.volume),
                caption: Self.volumeComparison(review.volume),
                systemImage: "scalemass.fill",
                color: GravityColor.strength
            ),
        ]
    }

    private static func exerciseCards(_ review: YearInReview) -> [WrappedCard] {
        var cards: [WrappedCard] = []
        if !review.topExercises.isEmpty {
            cards.append(WrappedCard(
                id: "top",
                eyebrow: "Deine Top-Übungen",
                value: review.topExercises[0].name,
                caption: "\(review.topExercises[0].sessions)-mal trainiert",
                systemImage: "dumbbell.fill",
                color: GravityColor.strength,
                lines: review.topExercises.dropFirst().map { "\($0.name) · \($0.sessions)×" }
            ))
        }
        let lifts = review.topExercises.compactMap { exercise in
            exercise.bestOneRepMax.map { "\(exercise.name): \(GravityFormat.weight($0.rounded()))" }
        }
        cards.append(WrappedCard(
            id: "records",
            eyebrow: "Bestleistungen",
            value: "\(review.personalRecords)",
            caption: "neue Bestwerte",
            systemImage: "trophy.fill",
            color: GravityColor.warning,
            lines: lifts.isEmpty ? [] : ["Geschätztes 1RM"] + lifts
        ))
        return cards
    }

    private static func habitCards(_ review: YearInReview) -> [WrappedCard] {
        var cards: [WrappedCard] = []
        cards.append(WrappedCard(
            id: "streak",
            eyebrow: "Längster Streak",
            value: "\(review.longestStreakWeeks)",
            caption: review.longestStreakWeeks == 1 ? "Woche am Stück im Ziel" : "Wochen am Stück im Ziel",
            systemImage: "flame.fill",
            color: GravityColor.accent
        ))
        if let hour = review.favoriteHour {
            var lines: [String] = []
            if let weekday = review.favoriteWeekday { lines.append("Lieblingstag: \(Self.weekdayName(weekday))") }
            if let month = review.busiestMonth { lines.append("Stärkster Monat: \(Self.monthName(month))") }
            if review.cardioMeters > 0 { lines.append("Cardio: \(GravityFormat.distance(review.cardioMeters))") }
            cards.append(WrappedCard(
                id: "habits",
                eyebrow: "Deine Trainingszeit",
                value: "\(hour) Uhr",
                caption: "startest du am liebsten",
                systemImage: "sun.max.fill",
                color: GravityColor.recovery,
                lines: lines
            ))
        }
        return cards
    }

    private static func weekdayName(_ weekday: Int) -> String {
        let names = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
        return names.indices.contains(weekday - 1) ? names[weekday - 1] : "–"
    }

    private static func monthName(_ month: Int) -> String {
        let symbols = Calendar.gravity.standaloneMonthSymbols
        return symbols.indices.contains(month - 1) ? symbols[month - 1] : "–"
    }

    /// Anschaulicher Vergleich für das Gesamtvolumen.
    private static func volumeComparison(_ kilograms: Double) -> String {
        let elephants = kilograms / 6_000
        if elephants >= 1 {
            return "so viel wie \(GravityFormat.number(elephants, maxFractionDigits: 1)) Elefanten"
        }
        let cars = kilograms / 1_500
        return cars >= 1 ? "so viel wie \(GravityFormat.number(cars, maxFractionDigits: 1)) Autos" : "Jedes Kilo zählt"
    }
}

/// Große Karte im Stil von Referenz 1 (design.md): Icon, großer Wert, kurze Zeilen.
struct WrappedCardView: View {
    let card: WrappedCard

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            Image(systemName: card.systemImage)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(card.color)
            Spacer()
            Text(card.eyebrow)
                .font(.title3.weight(.semibold))
                .foregroundStyle(GravityColor.textSecondary)
            Text(card.value)
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.4)
                .lineLimit(2)
                .foregroundStyle(GravityColor.textPrimary)
            Text(card.caption)
                .font(.title3)
                .foregroundStyle(card.color)
            if !card.lines.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(card.lines, id: \.self) { Text($0) }
                }
                .font(.body)
                .foregroundStyle(GravityColor.textSecondary)
                .padding(.top, GravitySpacing.small)
            }
            Spacer()
        }
        .padding(GravitySpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [card.color.opacity(0.35), GravityColor.surface], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: 28, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
