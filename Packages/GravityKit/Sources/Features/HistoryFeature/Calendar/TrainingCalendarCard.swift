import DesignSystem
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

/// Trainingskalender im Verlauf (AN-05): Woche, Monat oder Jahr als Heatmap der Gym-Trainingstage,
/// darunter Kennzahlen im Vergleich zum Vorzeitraum und die Trainings des gewählten Tages.
///
/// Alles liegt auf einer durchgehenden Fläche, getrennt nur durch feine Linien.
struct TrainingCalendarCard: View {
    /// Gym-Trainingstage, Schlüssel ist der Tagesbeginn.
    let days: [Date: TrainingDay]
    /// Kennzahlen der Gym-Trainings für die Zusammenfassung.
    let digests: [WorkoutDigest]
    /// Gym-Trainings, neueste zuerst, für die Liste unter dem Kalender.
    let workouts: [Workout]
    let calendar: TrainingCalendar
    var now: Date = .now

    @AppStorage("history.calendarScope") private var scope: CalendarScope = .month
    @State private var anchor: Date = .now
    @State private var selectedDay: Date?

    private var interval: DateInterval {
        calendar.interval(of: scope, containing: anchor)
    }

    private var canGoForward: Bool {
        interval.end <= now
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                CalendarScopePicker(selection: $scope)
                periodNavigation
                grid
            }
            .padding(GravitySpacing.medium)

            CardDivider()
            CalendarSummary(
                scope: scope,
                current: digests.filter { interval.contains($0.startedAt) },
                previous: digests.filter { calendar.previousInterval(of: scope, containing: anchor).contains($0.startedAt) }
            )

            if let listDay = listedDays {
                CardDivider()
                CalendarDayList(title: listDay.title, workouts: listDay.workouts)
            }
        }
        .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
        .animation(.snappy(duration: 0.25), value: scope)
        .animation(.snappy(duration: 0.25), value: selectedDay)
        .onChange(of: scope) { deselectIfOutside() }
        .onChange(of: anchor) { deselectIfOutside() }
    }

    // MARK: - Kopf

    private var periodNavigation: some View {
        HStack {
            CircleIconButton(systemImage: "chevron.left", label: "Zurück") {
                anchor = calendar.shift(anchor, scope: scope, by: -1)
            }
            Spacer()
            Button {
                anchor = now
                selectedDay = nil
            } label: {
                VStack(spacing: 2) {
                    Text(periodTitle)
                        .font(.headline)
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(periodSubtitle)
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Springt zum aktuellen Zeitraum")
            Spacer()
            CircleIconButton(systemImage: "chevron.right", label: "Weiter") {
                anchor = calendar.shift(anchor, scope: scope, by: 1)
            }
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)
        }
    }

    private var periodTitle: String {
        let start = interval.start
        switch scope {
        case .week:
            return "KW \(calendar.calendar.component(.weekOfYear, from: start))"
        case .month:
            return start.formatted(.dateTime.month(.wide).locale(GravityFormat.locale))
        case .year:
            return String(calendar.calendar.component(.year, from: start))
        }
    }

    private var periodSubtitle: String {
        let start = interval.start
        let last = interval.end.addingTimeInterval(-1)
        let trainingDays = calendar.days(in: interval).filter { (days[$0]?.sessions ?? 0) > 0 }.count
        let daysText = trainingDays == 1 ? "1 Trainingstag" : "\(trainingDays) Trainingstage"
        switch scope {
        case .week:
            let range = "\(start.formatted(.dateTime.day().month(.abbreviated).locale(GravityFormat.locale))) – "
                + last.formatted(.dateTime.day().month(.abbreviated).locale(GravityFormat.locale))
            return "\(range) · \(daysText)"
        case .month:
            return "\(calendar.calendar.component(.year, from: start)) · \(daysText)"
        case .year:
            return daysText
        }
    }

    // MARK: - Raster

    @ViewBuilder
    private var grid: some View {
        switch scope {
        case .week:
            WeekStrip(days: calendar.days(in: interval), trainingDays: days, calendar: calendar, now: now, selection: $selectedDay)
        case .month:
            MonthGrid(weeks: calendar.monthWeeks(containing: anchor), trainingDays: days, calendar: calendar, now: now, selection: $selectedDay)
        case .year:
            YearHeatmap(
                columns: calendar.yearColumns(containing: anchor),
                trainingDays: days,
                calendar: calendar,
                now: now,
                selection: $selectedDay
            )
        }
    }

    // MARK: - Trainings unter dem Kalender

    /// Gewählter Tag, sonst in der Wochenansicht die ganze Woche.
    private var listedDays: (title: String, workouts: [Workout])? {
        if let selectedDay {
            let end = calendar.calendar.date(byAdding: .day, value: 1, to: selectedDay) ?? selectedDay
            return (GravityFormat.day(selectedDay), workouts.filter { $0.startedAt >= selectedDay && $0.startedAt < end })
        }
        guard scope == .week else { return nil }
        return ("Diese Woche", workouts.filter { interval.contains($0.startedAt) })
    }

    private func deselectIfOutside() {
        if let selectedDay, !interval.contains(selectedDay) {
            self.selectedDay = nil
        }
    }
}

/// Feine Trennlinie innerhalb einer Fläche.
struct CardDivider: View {
    var body: some View {
        Rectangle()
            .fill(GravityColor.textPrimary.opacity(0.08))
            .frame(height: 1)
    }
}

/// Runder Knopf mit Symbol, z. B. zum Blättern.
struct CircleIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 36, height: 36)
                .background(GravityColor.surfaceElevated, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Umschalter Woche, Monat, Jahr als Pille.
struct CalendarScopePicker: View {
    @Binding var selection: CalendarScope
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(CalendarScope.allCases, id: \.self) { scope in
                Button {
                    selection = scope
                } label: {
                    Text(scope.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selection == scope ? GravityColor.textPrimary : GravityColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, GravitySpacing.xSmall)
                        .background {
                            if selection == scope {
                                Capsule()
                                    .fill(GravityColor.textPrimary.opacity(0.16))
                                    .matchedGeometryEffect(id: "selection", in: namespace)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == scope ? .isSelected : [])
            }
        }
        .padding(GravitySpacing.xxSmall)
        .background(GravityColor.surfaceElevated, in: .capsule)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

extension CalendarScope {
    var title: String {
        switch self {
        case .week: "Woche"
        case .month: "Monat"
        case .year: "Jahr"
        }
    }
}
