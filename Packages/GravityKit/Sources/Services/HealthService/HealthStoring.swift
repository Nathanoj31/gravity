import Domain
import Foundation

/// Körperwerte, die Gravity mit Apple Health abgleicht (DA-02, DA-03).
public enum HealthQuantityKind: String, CaseIterable, Codable, Sendable {
    case bodyMass
    case bodyFatPercentage
    case waistCircumference

    /// Passende Gravity-Messart.
    public var measurementKind: BodyMeasurementKind {
        switch self {
        case .bodyMass: .bodyWeight
        case .bodyFatPercentage: .bodyFat
        case .waistCircumference: .waist
        }
    }

    public init?(_ kind: BodyMeasurementKind) {
        guard let match = Self.allCases.first(where: { $0.measurementKind == kind }) else { return nil }
        self = match
    }
}

/// Ein Körperwert in Gravity-Einheiten: kg, Prozent (0–100) bzw. cm.
public struct HealthQuantitySample: Hashable, Sendable {
    /// UUID der Probe in Apple Health.
    public var healthID: String
    public var kind: HealthQuantityKind
    public var value: Double
    public var date: Date
    /// Von Gravity selbst geschrieben; wird beim Lesen übersprungen.
    public var isFromGravity: Bool

    public init(healthID: String, kind: HealthQuantityKind, value: Double, date: Date, isFromGravity: Bool = false) {
        self.healthID = healthID
        self.kind = kind
        self.value = value
        self.date = date
        self.isFromGravity = isFromGravity
    }
}

/// Ein Training, das Gravity nach Apple Health schreibt (DA-02).
public struct HealthWorkoutRecord: Hashable, Sendable {
    public enum Activity: String, Sendable {
        case strength
        case cardio
    }

    public var gravityID: UUID
    public var activity: Activity
    public var start: Date
    public var end: Date
    public var title: String?
    /// Aktive Energie in kcal, die die Apple Watch in dieser Zeit gemessen hat (F1).
    public var activeEnergy: Double?
    /// Pulswerte der Apple Watch aus dieser Zeit; Health zeigt sie dann am Training an (F1).
    public var heartRates: [HealthReading]

    public init(
        gravityID: UUID,
        activity: Activity,
        start: Date,
        end: Date,
        title: String? = nil,
        activeEnergy: Double? = nil,
        heartRates: [HealthReading] = []
    ) {
        self.gravityID = gravityID
        self.activity = activity
        self.start = start
        self.end = end
        self.title = title
        self.activeEnergy = activeEnergy
        self.heartRates = heartRates
    }
}

/// Ein Training aus Apple Health, z. B. von der Apple Watch (DA-06).
public struct HealthWorkoutSample: Hashable, Sendable {
    public var healthID: String
    /// Deutscher Name der Aktivität, z. B. „Laufen“.
    public var activityName: String
    public var isCardio: Bool
    public var start: Date
    public var end: Date
    public var distanceMeters: Double?
    public var activeEnergy: Double?
    /// Von Gravity selbst geschrieben; wird beim Import übersprungen.
    public var isFromGravity: Bool

    public init(
        healthID: String,
        activityName: String,
        isCardio: Bool,
        start: Date,
        end: Date,
        distanceMeters: Double? = nil,
        activeEnergy: Double? = nil,
        isFromGravity: Bool = false
    ) {
        self.healthID = healthID
        self.activityName = activityName
        self.isCardio = isCardio
        self.start = start
        self.end = end
        self.distanceMeters = distanceMeters
        self.activeEnergy = activeEnergy
        self.isFromGravity = isFromGravity
    }
}

/// Zugriff auf Apple Health (architecture.md, Abschnitt 5). Die echte Implementierung ist `HealthKitStore`,
/// für Tests und Previews gibt es `PreviewHealthStore`.
///
/// Alle Werte sind Gravity-Typen; HealthKit-Typen bleiben in der Implementierung.
public protocol HealthStoring: Sendable {
    /// `false` z. B. auf dem iPad ohne Health-App.
    var isAvailable: Bool { get }
    /// Fragt die Berechtigungen an. Health zeigt den Dialog nur beim ersten Mal.
    func requestAuthorization() async throws
    /// Speichert einen Körperwert und gibt die Health-ID zurück.
    func save(_ kind: HealthQuantityKind, value: Double, date: Date, gravityID: UUID) async throws -> String
    /// Speichert ein Training und gibt die Health-ID zurück.
    func save(_ workout: HealthWorkoutRecord) async throws -> String
    /// Körperwerte ab `start`, älteste zuerst.
    func samples(of kind: HealthQuantityKind, since start: Date) async throws -> [HealthQuantitySample]
    /// Trainings ab `start`, älteste zuerst (DA-06).
    func workouts(since start: Date) async throws -> [HealthWorkoutSample]
    /// Herzfrequenz und aktive Energie im Zeitraum, ohne die Werte, die Gravity selbst geschrieben hat.
    func metrics(from start: Date, to end: Date) async throws -> WorkoutHealthMetrics
    /// Ein Durchschnittswert je Tag ab `start`, älteste zuerst; Tage ohne Messung fehlen.
    func dailyAverages(of kind: HealthTrendKind, since start: Date) async throws -> [HealthReading]
    /// Alle Pulswerte im Zeitraum, älteste zuerst (für Pulszonen); ohne Gravitys eigene Kopien.
    func heartRateSamples(from start: Date, to end: Date) async throws -> [HealthReading]
    /// Geburtsdatum und Geschlecht aus dem Health-Profil; leer, wenn nicht freigegeben.
    func fitnessProfile() -> FitnessProfile
    /// Eine Summe je Tag ab `start`, älteste zuerst; Tage ohne Eintrag fehlen.
    func dailySums(of kind: HealthNutritionKind, since start: Date) async throws -> [HealthReading]
    /// Abschnitte, in denen geschlafen wurde (ohne „Im Bett“ und „Wach“), ab `start`, älteste zuerst.
    func sleepIntervals(since start: Date) async throws -> [DateInterval]
    /// Löscht alles, was Gravity selbst nach Health geschrieben hat (Trainings, Körperwerte, Puls- und
    /// Energie-Kopien), und gibt die Anzahl gelöschter Einträge zurück. Daten anderer Apps bleiben.
    func deleteGravityData() async throws -> Int
    /// Meldet neue Schlafdaten, auch wenn die App im Hintergrund ist (Erinnerung nach dem Aufwachen).
    /// `onChange` läuft zu Ende, bevor Health die Meldung als verarbeitet ansieht.
    func observeSleep(_ onChange: @escaping @Sendable () async -> Void)
}

public extension HealthStoring {
    /// Standard ohne Beobachtung (Previews, Tests).
    func observeSleep(_ onChange: @escaping @Sendable () async -> Void) {}
}

/// Ernährungswerte, die Gravity aus Apple Health liest (z. B. aus einer Tracking-App).
public enum HealthNutritionKind: String, CaseIterable, Sendable {
    /// Protein in Gramm.
    case protein
    /// Aufgenommene Energie in kcal.
    case dietaryEnergy
}

/// Fitnesswerte, die Apple Health täglich misst (Herz & Fitness).
public enum HealthTrendKind: String, CaseIterable, Sendable {
    /// VO₂max in ml/(kg·min).
    case vo2Max
    /// Ruhepuls in Schlägen pro Minute.
    case restingHeartRate
    /// Herzfrequenzvariabilität (SDNN) in Millisekunden, misst die Apple Watch vor allem nachts.
    case heartRateVariability
}
