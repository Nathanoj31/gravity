import DesignSystem
import Domain
import Foundation
import InsightsEngine
import SwiftUI

// Ernährung & Schlaf: Werte aus Apple Health, die andere Apps eintragen (Ernährungs-App, Apple Watch).
// Gravity speichert sie nicht, sondern liest sie bei jeder Anzeige frisch.

/// Protein und Kalorien von heute gegen die Tagesziele, dazu Protein je kg Körpergewicht.
struct NutritionTile: DashboardTile {
    let id = "nutrition"
    let title = "Ernährung"
    let section = DashboardSection.nutritionSleep
    let summary = "Protein und Kalorien, die heute in Apple Health eingetragen sind (z. B. aus einer Ernährungs-App), "
        + "gegen deine Tagesziele. Die Marke zeigt 70 % des Protein-Ziels. Dazu Protein je kg Körpergewicht."
    let isWide = true

    func destination(_ data: DashboardData) -> DashboardDestination? {
        data.fitness == nil ? nil : .route(.nutrition)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.protein)
        }
        let calendar = Calendar.current
        let today = { (readings: [HealthReading]) in
            readings.last { calendar.isDate($0.date, inSameDayAs: data.now) }?.value ?? 0
        }
        return AnyView(NutritionTileView(
            protein: today(fitness.protein),
            energy: today(fitness.dietaryEnergy),
            proteinGoal: data.proteinGoal,
            energyGoal: data.energyGoal,
            bodyWeight: data.bodyWeights.last?.value
        ))
    }
}

/// Schlafdauer der letzten Nacht mit Verlauf der letzten 7 Nächte.
struct SleepTile: DashboardTile {
    let id = "sleep"
    let title = "Schlaf"
    let section = DashboardSection.nutritionSleep
    let summary = "Wie lange du letzte Nacht geschlafen hast (ohne Wachphasen), aus Apple Health. Die Linie zeigt die letzten 7 Nächte."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        data.fitness == nil ? nil : .route(.sleep)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.sleep)
        }
        guard let last = fitness.sleep.last else {
            return AnyView(GravityTile(
                title: title, value: "–", subtitle: "Noch kein Schlaf in Health", accent: GravityColor.Data.sleep, showsDisclosure: false
            ))
        }
        let recent = fitness.sleep.suffix(7).map { $0.asleep / 3_600 }
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.hours(last.asleep),
            subtitle: SleepText.nightTitle(last, now: data.now),
            accent: GravityColor.Data.sleep
        ) {
            if recent.count < 2 {
                TileChartHint("Verlauf ab der 2. Nacht")
            } else {
                MiniLineChart(values: Array(recent), color: GravityColor.Data.sleep)
            }
        })
    }
}

/// Regelmäßigkeit: wie stark Einschlaf- und Aufwachzeit über 14 Nächte schwanken.
struct SleepRegularityTile: DashboardTile {
    let id = "sleepRegularity"
    let title = "Regelmäßigkeit"
    let section = DashboardSection.nutritionSleep
    let summary = "Wie stark deine Einschlaf- und Aufwachzeit in den letzten 14 Nächten schwanken (Mittel beider Werte). "
        + "Bis ±30 min gilt als regelmäßig."

    func destination(_ data: DashboardData) -> DashboardDestination? {
        data.fitness == nil ? nil : .route(.sleep)
    }

    func makeView(_ data: DashboardData) -> AnyView {
        guard let fitness = data.fitness else {
            return FitnessTileSupport.placeholder(title: title, accent: GravityColor.Data.sleep)
        }
        let recent = fitness.sleep.filter { $0.end > data.now.addingTimeInterval(-Double(SleepRegularity.defaultNights) * 86_400) }
        guard let regularity = SleepRegularity(recent) else {
            return AnyView(GravityTile(
                title: title,
                value: "–",
                subtitle: "Ab 3 Nächten in Health",
                accent: GravityColor.Data.sleep,
                showsDisclosure: false
            ))
        }
        return AnyView(GravityTile(
            title: title,
            value: GravityFormat.deviation(regularity.averageDeviation),
            subtitle: SleepText.rating(regularity.rating),
            subtitleColor: SleepText.color(regularity.rating),
            accent: GravityColor.Data.sleep
        ) {
            SleepWindowStrip(nights: recent)
        })
    }
}

// MARK: - Texte

/// Gemeinsame Texte und Farben für Schlaf-Kacheln und die Schlaf-Detailseite.
enum SleepText {
    static func rating(_ rating: SleepRegularity.Rating) -> String {
        switch rating {
        case .regular: String(localized: "Regelmäßig")
        case .moderate: String(localized: "Mittel")
        case .irregular: String(localized: "Unregelmäßig")
        }
    }

    static func color(_ rating: SleepRegularity.Rating) -> Color {
        switch rating {
        case .regular: GravityColor.Status.success
        case .moderate: GravityColor.Status.warning
        case .irregular: GravityColor.Status.alert
        }
    }

    /// „Letzte Nacht“ oder „Nacht zum Mo., 7. Dez.“.
    static func nightTitle(_ night: SleepNight, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(night.end, inSameDayAs: now) { return String(localized: "Letzte Nacht") }
        let day = night.end.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(GravityFormat.locale))
        return String(localized: "Nacht zum \(day)")
    }

    /// Uhrzeit aus Sekunden seit 12 Uhr mittags, z. B. `23:31`.
    static func clock(sinceNoon seconds: TimeInterval) -> String {
        let minutes = (Int((seconds / 60).rounded()) + 12 * 60) % (24 * 60)
        return String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }
}

// MARK: - Ansichten

/// Breite Ernährungs-Kachel: Protein und Kalorien nebeneinander, darunter Protein je kg.
struct NutritionTileView: View {
    let protein: Double
    let energy: Double
    let proteinGoal: Double
    let energyGoal: Double
    let bodyWeight: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack {
                Text("Ernährung")
                    .font(GravityFont.tileTitle)
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.gravity(.subheadline, weight: .medium))
                    .foregroundStyle(GravityColor.textTertiary)
                    .accessibilityHidden(true)
            }
            HStack(alignment: .top, spacing: GravitySpacing.medium) {
                NutritionGauge(
                    title: String(localized: "Protein"),
                    value: protein,
                    unit: "g",
                    goal: proteinGoal,
                    color: GravityColor.Data.protein,
                    marker: NutritionGoals.proteinReminderShare
                )
                NutritionGauge(
                    title: String(localized: "Kalorien"),
                    value: energy,
                    unit: "kcal",
                    goal: energyGoal,
                    color: GravityColor.Data.energy
                )
            }
            Rectangle()
                .fill(GravityColor.hairline)
                .frame(height: 1)
            HStack {
                Text(bodyWeightTitle)
                    .foregroundStyle(GravityColor.textSecondary)
                Spacer()
                Text(proteinPerKilogram)
                    .fontWeight(.semibold)
                    .foregroundStyle(GravityColor.textPrimary)
                    .monospacedDigit()
            }
            .font(.gravity(.subheadline))
        }
        .padding(GravitySpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelSurface()
        .clipShape(.rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var bodyWeightTitle: String {
        guard let bodyWeight else { return String(localized: "Protein je kg") }
        return String(localized: "Protein je kg (\(GravityFormat.weight(bodyWeight)))")
    }

    private var proteinPerKilogram: String {
        guard let bodyWeight, bodyWeight > 0 else { return "–" }
        return "\(GravityFormat.number(protein / bodyWeight, maxFractionDigits: 2)) g/kg"
    }
}

/// Wert gegen Tagesziel mit Fortschrittsbalken; optional mit Marke (z. B. 70 % für die Erinnerung).
struct NutritionGauge: View {
    let title: String
    let value: Double
    let unit: String
    let goal: Double
    let color: Color
    var marker: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(title)
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(GravityFormat.number(value.rounded(), maxFractionDigits: 0))
                    .font(GravityFont.tileValue)
                    .monospacedDigit()
                Text(unit)
                    .font(.gravity(.subheadline, weight: .medium))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Text("von \(GravityFormat.number(goal, maxFractionDigits: 0))")
                .font(.gravity(.caption))
                .foregroundStyle(GravityColor.textSecondary)
            GoalBar(share: goal > 0 ? value / goal : 0, color: color, marker: marker)
                .padding(.top, GravitySpacing.xxSmall)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Fortschrittsbalken mit optionaler weißer Marke.
struct GoalBar: View {
    let share: Double
    let color: Color
    var marker: Double?
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(color.opacity(0.22))
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * min(max(share, 0), 1))
                if let marker {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(.white.opacity(0.6))
                        .frame(width: 2, height: height + 6)
                        .offset(x: proxy.size.width * marker - 1)
                }
            }
        }
        .frame(height: height)
    }
}

/// Mini-Schlaffenster für die Kachel: jede Nacht ein feiner Streifen von Einschlafen bis Aufwachen.
struct SleepWindowStrip: View {
    let nights: [SleepNight]

    var body: some View {
        let domain = SleepWindowDomain(nights)
        GeometryReader { proxy in
            let rowHeight = proxy.size.height / CGFloat(max(nights.count, 1))
            ForEach(Array(nights.enumerated()), id: \.offset) { index, night in
                let range = domain.range(of: night, width: proxy.size.width)
                Capsule()
                    .fill(GravityColor.Data.sleep.opacity(index == nights.count - 1 ? 1 : 0.55))
                    .frame(width: max(range.upperBound - range.lowerBound, 2), height: max(rowHeight - 1, 1))
                    .offset(x: range.lowerBound, y: CGFloat(index) * rowHeight)
            }
        }
    }
}

/// Sichtbarer Uhrzeit-Bereich für Schlaffenster: volle Stunden um früheste Einschlaf- und späteste Aufwachzeit.
struct SleepWindowDomain {
    let lower: TimeInterval
    let upper: TimeInterval

    init(_ nights: [SleepNight], calendar: Calendar = .current) {
        let bedtimes = nights.map { SleepRegularity.secondsSinceNoon($0.start, calendar: calendar) }
        let wakes = nights.map { SleepRegularity.secondsSinceNoon($0.end, calendar: calendar) }
        lower = ((bedtimes.min() ?? 39_600) / 3_600).rounded(.down) * 3_600
        upper = max(((wakes.max() ?? 68_400) / 3_600).rounded(.up) * 3_600, lower + 3_600)
    }

    /// Volle Stunden für Achsenbeschriftungen, alle `step` Stunden.
    func hours(step: Int = 2) -> [TimeInterval] {
        stride(from: lower, through: upper, by: Double(step) * 3_600).map { $0 }
    }

    func position(_ seconds: TimeInterval, width: CGFloat) -> CGFloat {
        CGFloat((seconds - lower) / (upper - lower)) * width
    }

    func range(of night: SleepNight, width: CGFloat, calendar: Calendar = .current) -> ClosedRange<CGFloat> {
        let start = position(SleepRegularity.secondsSinceNoon(night.start, calendar: calendar), width: width)
        let end = position(SleepRegularity.secondsSinceNoon(night.end, calendar: calendar), width: width)
        return min(start, end)...max(start, end)
    }
}
