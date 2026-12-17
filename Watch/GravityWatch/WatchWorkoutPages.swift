import SwiftUI
import WatchKit
import WatchLink

/// Seiten im laufenden Training, zum Wischen nach links und rechts (Ideenliste 15.12., Punkte 7–9, Wahl 17.12.2026):
/// 1 Satz bzw. Pause mit Gesamtzeit oben links, 2 Übersicht mit kcal, Puls und Übungsliste, 3 Musik.
/// Waagrecht, weil die Digital Crown auf der Satz-Seite Gewicht und Wdh. ändert.
struct WatchWorkoutPager: View {
    let model: WatchWorkoutModel

    private enum Page: Hashable {
        case main
        case overview
        case music
    }

    @State private var page = Page.main

    var body: some View {
        TabView(selection: $page) {
            NavigationStack {
                WatchWorkoutMainPage(model: model)
            }
            .tag(Page.main)
            NavigationStack {
                WorkoutOverviewPage(model: model) {
                    withAnimation { page = .main }
                }
            }
            .tag(Page.overview)
            // Steuert, was gerade auf dem iPhone läuft (auch Spotify), ohne Anmeldung auf der Uhr.
            NowPlayingView()
                .tag(Page.music)
        }
        .tabViewStyle(.page)
    }
}

/// Gesamtzeit des Trainings, gelb oben links (Punkt 7).
struct ElapsedTimeLabel: View {
    let startedAt: Date?

    var body: some View {
        if let startedAt {
            Text(timerInterval: startedAt...Date.distantFuture, countsDown: false)
                .font(.watch(.footnote, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(WatchColor.streak)
                .accessibilityLabel(Text("Trainingsdauer"))
        }
    }
}

/// Übersicht (Variante C mit Kopf aus D): oben kcal und Puls groß, Fortschritt der Sätze, darunter die Übungen.
/// Ein Tipp auf eine offene Übung macht sie als Nächstes und springt zurück zur Satz-Seite.
private struct WorkoutOverviewPage: View {
    let model: WatchWorkoutModel
    let onSelect: () -> Void

    var body: some View {
        let progress = model.state.setProgress
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    BigMetric(value: model.activeEnergy.map { Int($0.rounded()) }, unit: "kcal", color: WatchColor.strength)
                    BigMetric(value: model.heartRate, unit: "bpm", color: WatchColor.heart)
                }
                ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                    .tint(WatchColor.strength)
                Text("\(progress.done) von \(progress.total) Sätzen")
                    .font(.watch(.footnote))
                    .foregroundStyle(WatchColor.secondary)
                VStack(spacing: 4) {
                    ForEach(model.state.exercises) { item in
                        Button {
                            model.startExercise(item.id)
                            onSelect()
                        } label: {
                            ExerciseRow(item: item, isCurrent: item.id == model.state.currentExerciseID)
                        }
                        .buttonStyle(.plain)
                        .disabled(item.isDone)
                    }
                }
                .padding(.top, 2)
            }
        }
        .navigationTitle("Übersicht")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ElapsedTimeLabel(startedAt: model.state.startedAt)
            }
        }
    }
}

/// Große Zahl mit Einheit darunter; „–“, solange es noch keinen Wert gibt.
private struct BigMetric: View {
    let value: Int?
    let unit: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value.map(String.init) ?? "–")
                .font(.watch(size: 30, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(unit)
                .font(.watch(.caption2))
                .foregroundStyle(WatchColor.tertiary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Eine Übung: Haken (fertig), roter Punkt (gerade dran) oder Kreis (offen), Name, Sätze.
private struct ExerciseRow: View {
    let item: WatchWorkoutState.ExerciseItem
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 14)
            Text(item.name)
                .font(.watch(.footnote, weight: isCurrent ? .semibold : .regular))
                .foregroundStyle(item.isDone ? WatchColor.tertiary : .white)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text("\(item.doneSets)/\(item.totalSets)")
                .font(.watch(.footnote))
                .monospacedDigit()
                .foregroundStyle(WatchColor.tertiary)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(isCurrent ? WatchColor.tile : .clear, in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .accessibilityHint(item.isDone ? Text("Erledigt") : Text("Als Nächstes machen"))
    }

    private var symbol: String {
        if item.isDone { return "checkmark" }
        return isCurrent ? "circle.fill" : "circle"
    }

    private var color: Color {
        if item.isDone { return WatchColor.success }
        return isCurrent ? WatchColor.accent : WatchColor.tertiary
    }
}
