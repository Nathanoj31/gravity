import DesignSystem
import Foundation
import InsightsEngine
import Persistence
import SwiftUI

/// Trainingskalender im Verlauf (AN-05): Woche, Monat oder Jahr als Heatmap der Trainingstage,
/// darunter Kennzahlen im Vergleich zum Vorzeitraum und die Trainings des gewählten Tages.
///
/// Alles liegt auf einer durchgehenden Fläche, getrennt nur durch feine Linien.
struct TrainingCalendarCard: View {
    /// Trainingstage, Schlüssel ist der Tagesbeginn.
    let days: [Date: TrainingDay]
    /// Tage mit Zuhause- oder GtG-Einheit; ohne Gym-Training als violetter Ring (Jonathans Wahl 5C).
    var homeDays: Set<Date> = []
    /// Kennzahlen der gezählten Trainings für die Zusammenfassung.
    let digests: [WorkoutDigest]
    /// Gezählte Trainings, neueste zuerst, für die Liste unter dem Kalender.
    let workouts: [Workout]
    let calendar: TrainingCalendar
    /// Jahre mit Trainings, für die es einen Rückblick gibt.
    var reviewYears: Set<Int> = []
    /// Öffnet Gravity Wrapped für ein Jahr; in der Jahresansicht als Zeile unter den Kennzahlen.
    var onOpenWrapped: @MainActor (Int) -> Void = { _ in }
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

            if scope == .year, selectedDay == nil, reviewYears.contains(displayedYear) {
                CardDivider()
                wrappedRow
            }
        }
        .panelSurface()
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
                        .font(.gravity(.headline))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(periodSubtitle)
                        .font(.gravity(.caption))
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

    private var displayedYear: Int {
        calendar.calendar.component(.year, from: interval.start)
    }

    /// Jahresrückblick passend zum angezeigten Jahr.
    private var wrappedRow: some View {
        Button {
            onOpenWrapped(displayedYear)
        } label: {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "sparkles")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.Data.records)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gravity Wrapped \(String(displayedYear))")
                        .font(.gravity(.subheadline, weight: .semibold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text("Dein Jahresrückblick")
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
            }
            .padding(GravitySpacing.medium)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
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

    /// Zeitraum, darunter wie viele Trainings es waren. Die Trainingstage stehen in der Zusammenfassung,
    /// hier nur die Einheiten, damit „3 Trainings“ und „2 Trainingstage“ nicht gegeneinander stehen.
    private var periodSubtitle: String {
        let start = interval.start
        let last = interval.end.addingTimeInterval(-1)
        let sessions = calendar.days(in: interval).reduce(0) { $0 + (days[$1]?.sessions ?? 0) }
        let sessionsText = sessions == 1 ? "1 Training" : "\(sessions) Trainings"
        switch scope {
        case .week:
            let range = "\(start.formatted(.dateTime.day().month(.abbreviated).locale(GravityFormat.locale))) – "
                + last.formatted(.dateTime.day().month(.abbreviated).locale(GravityFormat.locale))
            return "\(range) · \(sessionsText)"
        case .month:
            return "\(calendar.calendar.component(.year, from: start)) · \(sessionsText)"
        case .year:
            return sessionsText
        }
    }

    // MARK: - Raster

    @ViewBuilder
    private var grid: some View {
        switch scope {
        case .week:
            WeekStrip(
                days: calendar.days(in: interval),
                trainingDays: days,
                homeDays: homeDays,
                calendar: calendar,
                now: now,
                selection: $selectedDay
            )
        case .month:
            MonthGrid(
                weeks: calendar.monthWeeks(containing: anchor),
                trainingDays: days,
                homeDays: homeDays,
                calendar: calendar,
                now: now,
                selection: $selectedDay
            )
        case .year:
            YearHeatmap(
                year: displayedYear,
                trainingDays: days,
                homeDays: homeDays,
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
            .fill(GravityColor.hairline)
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
                .font(.gravity(.subheadline, weight: .semibold))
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
                        .font(.gravity(.subheadline, weight: .semibold))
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
