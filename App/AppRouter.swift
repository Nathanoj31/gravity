import Analytics
import Domain
import Foundation
import HistoryFeature
import HomeFeature
import Observation
import PlansFeature
import SearchFeature
import SwiftUI

/// Die Tabs der Pill-Navigation (NAV-01) plus die Schnellsuche (NAV-02).
enum AppTab: Hashable {
    case home
    case training
    case history
    case body
    case search
}

/// Bildschirme, die als Sheet über den Tabs erscheinen.
/// Womit ein Training startet (WO-01, PL-01, PL-04).
enum WorkoutStart: Hashable {
    case free
    case planDay(UUID)
    case template(UUID)
    case repeatWorkout(UUID)
    /// Max-Test mit Grundübungen und aktuellen Skill-Stufen (CA-09).
    case maxTest
    /// Zuhause-Vorlage als Live-Training, z. B. die Samstagseinheit (`HomeRoutine.id`).
    case homeRoutine(String)
}

/// Woche, für die der Wochen-Rückblick als Story im Vollbild erscheint.
struct WeekStoryRequest: Identifiable, Equatable {
    let date: Date

    var id: Date { date }
}

enum AppSheet: Identifiable, Equatable {
    case settings
    case startWorkout(WorkoutStart)
    case addPastWorkout
    case editWorkout(UUID)

    var id: String {
        switch self {
        case .settings: "settings"
        case .startWorkout(let start): "startWorkout-\(String(describing: start))"
        case .addPastWorkout: "addPastWorkout"
        case .editWorkout(let id): "editWorkout-\(id.uuidString)"
        }
    }
}

/// Ziele innerhalb der Navigations-Stacks der Tabs, die Features nicht selbst kennen.
enum AppDestination: Hashable {
    case exercises
    /// Skill-Baum (CA-05).
    case skills
    case exercise(UUID)
    case workout(UUID)
    /// Ziele mit Prognose (AN-17).
    case goals
}

/// Ziele, die von überall angesteuert werden können: aus Features, Deep Links
/// (`gravity://training`) und später App Intents (SY-03).
enum AppRoute: Equatable {
    case tab(AppTab)
    case settings
    /// Startet ein freies Training bzw. öffnet das laufende (WO-01).
    case workout
    /// Wochen-Rückblick als Story (`gravity://woche`).
    case weekStory
    /// Startet einen Tag des Splits (`gravity://plantag/<id>`, Widget „Heute“).
    case planDay(UUID)

    static let urlScheme = "gravity"

    /// Liest Deep Links wie `gravity://home`, `gravity://workout`, `gravity://settings`
    /// oder `gravity://plantag/<id>` (Widget „Heute“).
    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.urlScheme, let host = url.host()?.lowercased() else { return nil }
        if let route = Self.hostRoutes[host] {
            self = route
        } else if Self.planDayHosts.contains(host),
                  let id = url.pathComponents.dropFirst().first.flatMap(UUID.init(uuidString:)) {
            self = .planDay(id)
        } else {
            return nil
        }
    }

    private static let planDayHosts: Set<String> = ["plantag", "planday"]

    private static let hostRoutes: [String: AppRoute] = [
        "home": .tab(.home),
        "training": .tab(.training),
        "history": .tab(.history), "verlauf": .tab(.history),
        "body": .tab(.body), "koerper": .tab(.body),
        "search": .tab(.search), "suche": .tab(.search),
        "settings": .settings, "einstellungen": .settings,
        "workout": .workout, "start": .workout,
        "week": .weekStory, "woche": .weekStory, "wochenrueckblick": .weekStory,
    ]
}

/// Zentrale Navigation. Features kennen sich nicht gegenseitig; sie melden Absichten
/// (z. B. `HomeAction`), und der Router übersetzt sie in Routen.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    var presentedSheet: AppSheet?
    /// Live-Workout im Vollbild.
    var isWorkoutPresented = false
    /// Handstand-Einheit mit Halte-Timer im Vollbild.
    var isHandstandPresented = false
    /// Wochen-Rückblick als Story im Vollbild.
    var presentedWeekStory: WeekStoryRequest?
    /// Monats-Wrapped im Vollbild (Home-Karte am Monatsanfang).
    var presentedMonthWrapped: ReviewMonth?
    /// Navigations-Stacks der Tabs.
    var paths: [AppTab: NavigationPath] = [:]
    /// Ob gerade ein Training läuft; setzt der `RootView` aus dem `WorkoutSessionController`.
    var hasActiveWorkout = false

    func navigate(to route: AppRoute) {
        switch route {
        case .tab(let tab):
            presentedSheet = nil
            selectedTab = tab
        case .settings:
            presentedSheet = .settings
        case .workout:
            openWorkout()
        case .weekStory:
            openWeekStory()
        case .planDay(let id):
            openWorkout(.planDay(id))
        }
    }

    func handle(url: URL) {
        guard let route = AppRoute(url: url) else { return }
        navigate(to: route)
    }

    func handle(_ action: HomeAction) {
        switch action {
        case .startFreeWorkout, .startCardio, .resumeWorkout:
            openWorkout()
        case .openPlans:
            navigate(to: .tab(.training))
        case .logBodyWeight, .openBody:
            navigate(to: .tab(.body))
        case .openExercise(let id):
            push(.exercise(id), on: .home)
        case .openWorkout(let id):
            push(.workout(id), on: .home)
        case .openWeekStory, .openMonthWrapped:
            openStory(action)
        case .startPlanDay(let id):
            openWorkout(.planDay(id))
        case .openGoals:
            push(.goals, on: .home)
        case .logGtGSet, .undoGtGSet:
            // Zählt der App-Container (`AppContainer.gtg`), ohne Navigation.
            break
        case .startReminder(let kind):
            openReminder(kind)
        }
    }

    /// Ob zu einer Erinnerung etwas gestartet werden kann (Knopf auf der Tagesleiste „Dein Tag“).
    static func canStartReminder(_ kind: ReminderKind) -> Bool {
        kind.isStartable || kind == .gtg
    }

    /// Startet die Sache einer Erinnerung (Mitteilungs-Knopf, Tagesleiste). GtG zählt der HomeTab selbst.
    func openReminder(_ kind: ReminderKind) {
        switch kind {
        case .maxTest:
            openWorkout(.maxTest)
        case .handstand:
            startHomeRoutine(HomeRoutine.handstand.id)
        case .saturdaySession:
            startHomeRoutine(HomeRoutine.saturday.id)
        case .gtg, .creatine, .phoneAway, .protein, .gymHours:
            selectedTab = .home
        }
    }

    func handle(_ action: TrainingAction) {
        switch action {
        case .startFreeWorkout, .resumeWorkout:
            openWorkout()
        case .startPlanDay(let id):
            openWorkout(.planDay(id))
        case .startTemplate(let id):
            openWorkout(.template(id))
        case .startHomeRoutine(let id):
            startHomeRoutine(id)
        case .addPastWorkout:
            presentedSheet = .addPastWorkout
        case .openExercises:
            push(.exercises, on: .training)
        case .openSkills:
            push(.skills, on: .training)
        case .openGoals:
            push(.goals, on: .training)
        }
    }

    func handle(_ result: SearchResult) {
        switch result {
        case .exercise(let id): push(.exercise(id), on: .search)
        case .workout(let id): push(.workout(id), on: .search)
        }
    }

    func handle(_ action: HistoryAction) {
        switch action {
        case .addPastWorkout: presentedSheet = .addPastWorkout
        case .workout(let action): handle(action)
        }
    }

    /// Aktionen aus der Trainings-Detailansicht. Vorlagen speichert der AppContainer (siehe RootView).
    func handle(_ action: WorkoutDetailAction) {
        switch action {
        case .edit(let workout): present(.editWorkout(workout.id))
        case .repeatWorkout(let workout): openWorkout(.repeatWorkout(workout.id))
        case .saveTemplate: break
        }
    }

    /// Startet eine Zuhause-Vorlage: Handstand als Halte-Timer im Vollbild (läuft auch neben einem Gym-Training),
    /// alles andere als Live-Training mit Trainingsart „Zuhause“. Auch für Mitteilungs-Knöpfe der Erinnerungen.
    func startHomeRoutine(_ id: String) {
        if id == HomeRoutine.handstand.id {
            presentedSheet = nil
            isHandstandPresented = true
        } else {
            openWorkout(.homeRoutine(id))
        }
    }

    /// Öffnet das laufende Training oder den Start-Dialog.
    func openWorkout(_ start: WorkoutStart = .free) {
        if hasActiveWorkout {
            presentedSheet = nil
            isWorkoutPresented = true
        } else if presentedSheet != nil {
            present(.startWorkout(start))
        } else {
            presentedSheet = .startWorkout(start)
        }
    }

    /// Wochen-Rückblick oder Monats-Wrapped aus einer Home-Karte.
    private func openStory(_ action: HomeAction) {
        switch action {
        case .openWeekStory(let date):
            openWeekStory(date)
        case .openMonthWrapped(let month):
            guard !isWorkoutPresented else { return }
            presentedMonthWrapped = month
        default:
            break
        }
    }

    /// Öffnet den Wochen-Rückblick. Ohne Datum die Woche, um die es gerade geht: montags die vergangene.
    /// Während eines Trainings bleibt das Training vorne; die Story wartet auf Home.
    func openWeekStory(_ date: Date? = nil) {
        selectedTab = .home
        guard !isWorkoutPresented else { return }
        let request = WeekStoryRequest(date: date ?? Self.storyDate())
        guard presentedSheet != nil else {
            presentedWeekStory = request
            return
        }
        // Erst das offene Sheet schließen, sonst stören sich beide Animationen.
        presentedSheet = nil
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            presentedWeekStory = request
        }
    }

    /// Montags gilt die vergangene Woche, sonst die laufende (wie `WorkoutAnalytics.storyWeek`).
    private static func storyDate(now: Date = .now, calendar: Calendar = .current) -> Date {
        calendar.component(.weekday, from: now) == 2 ? calendar.date(byAdding: .day, value: -1, to: now) ?? now : now
    }

    /// Wechselt nach dem Schließen eines Sheets zum nächsten, ohne dass sich beide Animationen stören.
    func present(_ sheet: AppSheet) {
        presentedSheet = nil
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            presentedSheet = sheet
        }
    }

    /// Leert alle Navigations-Stacks, z. B. nachdem ein Backup eingespielt wurde.
    func resetNavigation() {
        paths = [:]
    }

    func path(for tab: AppTab) -> Binding<NavigationPath> {
        Binding { [weak self] in
            self?.paths[tab] ?? NavigationPath()
        } set: { [weak self] newValue in
            self?.paths[tab] = newValue
        }
    }

    private func push(_ destination: AppDestination, on tab: AppTab) {
        selectedTab = tab
        var path = paths[tab] ?? NavigationPath()
        path.append(destination)
        paths[tab] = path
    }
}
