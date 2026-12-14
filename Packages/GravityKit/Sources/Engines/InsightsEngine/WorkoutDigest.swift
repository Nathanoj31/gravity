import Domain
import Foundation
import StrengthEngine

/// Kennzahlen eines abgeschlossenen Trainings: die Eingabe aller Auswertungen.
public struct WorkoutDigest: Hashable, Sendable, Identifiable {
    public var id: UUID
    public var startedAt: Date
    public var duration: TimeInterval
    /// Arbeitsvolumen in kg.
    public var volume: Double
    public var workingSets: Int
    /// Gewichtete Sätze je Muskel (primär 1, sekundär 0,5).
    public var setsPerMuscle: [MuscleGroup: Double]
    public var personalRecords: Int
    /// Je Übung, wie sie im Vergleich zu ihrer letzten Einheit lief (Session-Score).
    public var exerciseProgress: [ExerciseProgress]
    /// Plan-Tag, falls das Training aus einem Plan kam (für „gleiche Trainingstage“).
    public var planDayID: UUID?
    /// Im Gym trainiert; nur solche Trainings zählen für Kalender und Streak (AN-05).
    public var isGymSession: Bool

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        duration: TimeInterval,
        volume: Double,
        workingSets: Int,
        setsPerMuscle: [MuscleGroup: Double] = [:],
        personalRecords: Int = 0,
        exerciseProgress: [ExerciseProgress] = [],
        planDayID: UUID? = nil,
        isGymSession: Bool = true
    ) {
        self.id = id
        self.startedAt = startedAt
        self.duration = duration
        self.volume = volume
        self.workingSets = workingSets
        self.setsPerMuscle = setsPerMuscle
        self.personalRecords = personalRecords
        self.exerciseProgress = exerciseProgress
        self.planDayID = planDayID
        self.isGymSession = isGymSession
    }

    /// Kurzfassung des Übungsvergleichs für die Anzeige, z. B. „2 besser · 3 gleich“.
    /// Neue Übungen zählen als „neu“; `nil`, wenn es keine Übung zum Vergleichen gab.
    public var progressSummary: String? {
        guard !exerciseProgress.isEmpty else { return nil }
        let parts: [(ExerciseProgress, String)] = [
            (.better, String(localized: "besser")),
            (.same, String(localized: "gleich")),
            (.worse, String(localized: "schwächer")),
            (.new, String(localized: "neu")),
        ]
        return parts.compactMap { kind, label in
            let count = exerciseProgress.count(where: { $0 == kind })
            return count > 0 ? "\(count) \(label)" : nil
        }
        .joined(separator: " · ")
    }

    /// Unter dieser Dauer gilt ein Training als Kurz- bzw. Testeinheit.
    public static let shortSessionLimit: TimeInterval = 5 * 60

    /// Kurz- oder Testeinheit (z. B. zwei Minuten, um die App auszuprobieren). Für sie gibt es keinen
    /// Session-Score, weil Volumen und Regelmäßigkeit daraus nichts Belastbares ablesen lassen.
    public var isShortSession: Bool {
        duration < Self.shortSessionLimit
    }
}

extension Calendar {
    /// Kalender für Auswertungen: Woche beginnt am Montag (ISO 8601, deutsch üblich).
    public static var gravity: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    func startOfWeek(for date: Date) -> Date {
        dateInterval(of: .weekOfYear, for: date)?.start ?? startOfDay(for: date)
    }
}
