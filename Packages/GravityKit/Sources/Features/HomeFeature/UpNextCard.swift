import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Zeile „Heute dran: Pull“ im Home-Kopf: welcher Tag des Splits dran ist, mit rundem roten Start-Knopf (PL-02).
///
/// Seit Runde 4 (5B) ohne eigene Fläche direkt unter der Begrüßung: Plan, Tag und Umfang links, rechts nur die Taste,
/// darunter seit dem Design-Review 15.12.2026 (8D) der Schnellzugriff als zwei Chips. Die Übungsliste
/// steht im Training-Tab. Gleiche Regel wie „Als Nächstes“ dort (`UpNextPlanDay`). Wurde heute schon
/// ein Tag des Plans trainiert, nennt die Karte ihn und die Taste tritt zurück, damit Home nicht zu einem
/// zweiten Training am selben Tag drängt.
struct UpNextCard: View {
    let upNext: UpNextPlanDay
    let hasActiveWorkout: Bool
    var now: Date = .now
    let onAction: @MainActor (HomeAction) -> Void
    /// Selbst gewählter Plan-Tag (Variante A, 15.12.2026): „Pull ⌄“ öffnet die Auswahl, z. B. nochmal Push.
    @State private var chosenDayID: UUID?

    /// Der Vorschlag oder der selbst gewählte Tag desselben Plans.
    private var shown: UpNextPlanDay {
        upNext.choosing(dayID: chosenDayID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            mainRow
            quickActions
        }
    }

    private var mainRow: some View {
        HStack(spacing: GravitySpacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(caption)
                    .font(.gravity(.caption, weight: .bold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                titleView
                Text(detail)
                    .font(.gravity(.footnote, weight: isDoneToday ? .semibold : .regular))
                    .foregroundStyle(isDoneToday ? GravityColor.Status.success : GravityColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            startButton
        }
    }

    /// Schnellzugriff in der Karte statt eigener Kreis-Reihe (Design-Review 15.12.2026, Variante 8D):
    /// andere Trainingsarten hinter einem Menü, Gewicht direkt.
    private var quickActions: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            // Läuft ein Training, gibt es kein zweites; Gewicht eintragen geht trotzdem.
            if !hasActiveWorkout {
                otherWorkoutMenu
            }
            Button { onAction(.logBodyWeight) } label: {
                chip(String(localized: "Gewicht"), systemImage: "scalemass")
            }
            .buttonStyle(.plain)
        }
    }

    private var otherWorkoutMenu: some View {
        Menu {
            Button("Freies Training", systemImage: "bolt.fill") { onAction(.startFreeWorkout) }
            Button("Cardio", systemImage: "figure.run") { onAction(.startCardio) }
            Button("Alle Pläne", systemImage: "list.bullet.rectangle") { onAction(.openPlans) }
        } label: {
            chip(String(localized: "Anderes Training"), systemImage: "chevron.down")
        }
    }

    private func chip(_ title: String, systemImage: String) -> some View {
        HStack(spacing: GravitySpacing.xxSmall) {
            Text(title)
            Image(systemName: systemImage)
                .font(.gravity(.caption, weight: .bold))
                .accessibilityHidden(true)
        }
        .font(.gravity(.footnote, weight: .semibold))
        .foregroundStyle(GravityColor.textPrimary)
        .lineLimit(1)
        .padding(.horizontal, GravitySpacing.small)
        .frame(minHeight: 34)
        .outlineBackground(Capsule())
    }

    @ViewBuilder private var titleView: some View {
        let font = Font.gravity(.title3, weight: .bold)
        if hasActiveWorkout {
            Text(title)
                .font(font)
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else {
            TitleMenu(title, font: font, options: dayOptions) { id in
                withAnimation(.snappy) { chosenDayID = id == upNext.day.id ? nil : id }
            }
        }
    }

    private var dayOptions: [TitleMenuOption] {
        shown.plan.orderedDays.map { day in
            TitleMenuOption(id: day.id, title: day.name, lastDone: day.lastFinishedAt, isSelected: day.id == shown.day.id, now: now)
        }
    }

    private var startButton: some View {
        Button(action: start) {
            Image(systemName: "play.fill")
                .font(.gravity(.title3, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .frame(width: 52, height: 52)
                .background(isProminent ? GravityColor.Action.primary : .clear, in: .circle)
                .overlay {
                    if !isProminent { Circle().strokeBorder(GravityColor.outline, lineWidth: 1.5) }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(isEmpty)
        .opacity(isEmpty ? 0.4 : 1)
        .accessibilityLabel(Text(buttonTitle))
    }

    private var isDoneToday: Bool {
        shown.doneToday != nil && !hasActiveWorkout && !shown.isChosen
    }

    private var isEmpty: Bool {
        !hasActiveWorkout && shown.day.orderedExercises.isEmpty
    }

    private var caption: String {
        if hasActiveWorkout { return String(localized: "Läuft gerade") }
        if shown.isChosen { return [String(localized: "Ausgewählt"), shown.plan.name].joined(separator: " · ") }
        // Feste Wochentage (Variante 2A, 14.12.2026): „Heute dran · Montag“, an freien Tagen „Ruhetag · Freitag dran“.
        if let date = shown.date {
            return GravityFormat.upNextLead(scheduledFor: date, isDoneToday: shown.doneToday != nil, now: now)
        }
        let lead = shown.doneToday == nil ? String(localized: "Heute dran") : String(localized: "Als Nächstes")
        return "\(lead) · \(shown.plan.name)"
    }

    private var title: String {
        hasActiveWorkout ? String(localized: "Training läuft") : shown.day.name
    }

    /// „5 Übungen · 17 Sätze“, nach einem Training am selben Tag „Push erledigt“.
    private var detail: String {
        if hasActiveWorkout { return String(localized: "Tippe zum Fortsetzen") }
        if !shown.isChosen, let done = shown.doneToday { return String(localized: "\(done.name) erledigt") }
        let exercises = shown.day.orderedExercises
        guard !exercises.isEmpty else { return String(localized: "Noch keine Übungen") }
        let sets = exercises.reduce(0) { $0 + $1.workingSetCount }
        let exerciseText = GravityFormat.count(exercises.count, "Übung", "Übungen")
        guard sets > 0 else { return exerciseText }
        return "\(exerciseText) · \(GravityFormat.count(sets, "Satz", "Sätze"))"
    }

    private var buttonTitle: String {
        hasActiveWorkout ? String(localized: "Fortsetzen") : String(localized: "\(shown.day.name) starten")
    }

    /// Nach einem Training am selben Tag und an freien Tagen fester Pläne tritt die Taste zurück.
    private var isProminent: Bool {
        if hasActiveWorkout || shown.isChosen { return true }
        if let date = shown.date, !Calendar.current.isDate(date, inSameDayAs: now) { return false }
        return shown.doneToday == nil
    }

    private func start() {
        onAction(hasActiveWorkout ? .resumeWorkout : .startPlanDay(shown.day.id))
        // Nach dem Start gilt wieder Gravitys Vorschlag.
        chosenDayID = nil
    }
}
