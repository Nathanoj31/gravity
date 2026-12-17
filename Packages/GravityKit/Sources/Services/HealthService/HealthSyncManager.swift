import Domain
import Foundation
import Observation
import Persistence
import SwiftData

/// Gleicht Gravity mit Apple Health ab (DA-02, DA-03, BO-01).
///
/// **Schreiben:** Die Datenbank ist die Warteschlange (Outbox). Jedes abgeschlossene Training und jeder
/// Körperwert ohne `healthKitID`, der nach dem Einschalten entstanden ist, gilt als offen. Ein
/// Abgleich schreibt alle offenen Einträge und merkt sich die Health-ID. Scheitert ein Eintrag,
/// bleibt er offen und wird beim nächsten Abgleich erneut versucht. So geht nichts verloren, auch
/// wenn die App zwischendurch beendet wird.
///
/// **Lesen:** Körpergewicht aus anderen Apps (z. B. einer Waage) wird als Messwert übernommen.
/// Werte, die Gravity selbst geschrieben hat, und bereits übernommene Werte werden übersprungen.
@MainActor
@Observable
public final class HealthSyncManager {
    public private(set) var isEnabled: Bool
    public private(set) var isSyncing = false
    public private(set) var lastSync: Date?
    /// Letzter Fehler als Text für die Einstellungen; `nil` nach einem erfolgreichen Abgleich.
    public private(set) var lastError: String?

    @ObservationIgnored let context: ModelContext
    @ObservationIgnored let store: any HealthStoring
    @ObservationIgnored let measurements: any BodyMeasurementRepository
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    /// Wie weit ein erster Import von Körpergewicht zurückreicht.
    @ObservationIgnored public var initialImportDays = 90

    /// So lange nach dem Ende wartet ein Training, bevor es nach Health geht: Die Apple Watch überträgt
    /// Puls und Energie mit Verzögerung, und das Training soll beides mitnehmen (F1). `nil` = sofort (Tests).
    @ObservationIgnored public var settleDelay: TimeInterval? = 10 * 60

    public init(
        context: ModelContext,
        store: any HealthStoring,
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.context = context
        self.store = store
        self.measurements = SwiftDataBodyMeasurementRepository(context: context)
        self.defaults = defaults
        self.now = now
        isEnabled = defaults.bool(forKey: Keys.enabled)
        lastSync = defaults.object(forKey: Keys.lastSync) as? Date
    }

    public var isAvailable: Bool {
        store.isAvailable
    }

    /// Fragt die Berechtigung an, schaltet den Abgleich ein und gleicht sofort ab.
    public func enable() async {
        do {
            try await store.requestAuthorization()
        } catch {
            lastError = error.localizedDescription
            return
        }
        isEnabled = true
        defaults.set(true, forKey: Keys.enabled)
        if defaults.object(forKey: Keys.enabledSince) == nil {
            defaults.set(now(), forKey: Keys.enabledSince)
        }
        await sync()
    }

    public func disable() {
        isEnabled = false
        defaults.set(false, forKey: Keys.enabled)
    }

    /// Schreibt offene Einträge und liest neue Körpergewichte. Ohne Einschalten passiert nichts.
    public func sync() async {
        guard isEnabled, !isSyncing, store.isAvailable else { return }
        isSyncing = true
        defer { isSyncing = false }

        await refreshAuthorizationIfNeeded()
        var errors: [String] = []
        await writePendingWorkouts(errors: &errors)
        await writePendingMeasurements(errors: &errors)
        await importBodyWeights(errors: &errors)

        lastError = errors.first
        if errors.isEmpty {
            let date = now()
            lastSync = date
            defaults.set(date, forKey: Keys.lastSync)
        }
    }

    /// Löscht alles, was Gravity nach Health geschrieben hat; Daten anderer Apps bleiben.
    /// - Returns: Anzahl der gelöschten Einträge.
    public func deleteGravityData() async throws -> Int {
        guard store.isAvailable else { throw HealthServiceError.notAvailable }
        return try await store.deleteGravityData()
    }

    /// Nach „Testdaten löschen“: löscht auf Wunsch Gravitys eigene Einträge in Health und holt
    /// Körpergewichte anderer Apps (z. B. einer Waage) der letzten `initialImportDays` Tage erneut.
    ///
    /// - Returns: Anzahl der in Health gelöschten Einträge (0 ohne Löschen).
    @discardableResult
    public func resetAfterDataReset(deletingGravityData: Bool) async throws -> Int {
        var deleted = 0
        if deletingGravityData {
            deleted = try await deleteGravityData()
        }
        defaults.removeObject(forKey: Keys.lastImport)
        await sync()
        return deleted
    }

    /// Herzfrequenz, Pulsverlauf und Energie während eines Trainings (DA-03); `nil` ohne Abgleich oder ohne Daten.
    public func metrics(for workout: Workout) async -> WorkoutHealthMetrics? {
        guard isEnabled, store.isAvailable, let end = workout.endedAt else { return nil }
        guard var metrics = try? await store.metrics(from: workout.startedAt, to: end), !metrics.isEmpty else { return nil }
        metrics.heartRateSamples = (try? await store.heartRateSamples(from: workout.startedAt, to: end)) ?? []
        return metrics
    }

    /// Werte für die Kacheln „Herz & Fitness“ und „Ernährung & Schlaf“: VO₂max, Ruhepuls, Protein, Kalorien
    /// und Schlaf der letzten `days` Tage, dazu Energie und Pulswerte der übergebenen Trainings. `nil` ohne Abgleich.
    ///
    /// Fragt die Leserechte für VO₂max, Ruhepuls, Geburtsdatum und Geschlecht einmal nach: Wer den
    /// Abgleich vor diesen Kacheln eingeschaltet hat, wurde danach noch nicht gefragt.
    public func fitnessData(for workouts: [Workout], days: Int = 90) async -> FitnessHealthData? {
        guard isEnabled, store.isAvailable else { return nil }
        await refreshAuthorizationIfNeeded()
        let since = now().addingTimeInterval(-Double(days) * 86_400)
        var data = FitnessHealthData(
            vo2Max: (try? await store.dailyAverages(of: .vo2Max, since: since)) ?? [],
            restingHeartRate: (try? await store.dailyAverages(of: .restingHeartRate, since: since)) ?? [],
            heartRateVariability: (try? await store.dailyAverages(of: .heartRateVariability, since: since)) ?? [],
            profile: store.fitnessProfile(),
            protein: (try? await store.dailySums(of: .protein, since: since)) ?? [],
            dietaryEnergy: (try? await store.dailySums(of: .dietaryEnergy, since: since)) ?? [],
            sleep: SleepNight.nights(from: (try? await store.sleepIntervals(since: since)) ?? [])
        )
        for workout in workouts {
            guard let end = workout.endedAt else { continue }
            if let energy = try? await store.metrics(from: workout.startedAt, to: end).activeEnergy {
                data.workoutEnergy[workout.id] = energy
            }
            if let samples = try? await store.heartRateSamples(from: workout.startedAt, to: end), !samples.isEmpty {
                data.workoutHeartRates[workout.id] = samples
            }
        }
        return data
    }

    /// Protein, das heute in Health eingetragen ist, in Gramm; 0 ohne Eintrag, `nil` ohne Abgleich.
    ///
    /// Für die Protein-Erinnerung am Abend: mit `NutritionGoals.isProteinBehind(_:goal:)` vergleichen.
    public func proteinToday() async -> Double? {
        guard isEnabled, store.isAvailable else { return nil }
        let today = Calendar.current.startOfDay(for: now())
        let sums = (try? await store.dailySums(of: .protein, since: today)) ?? []
        return sums.last { Calendar.current.isDate($0.date, inSameDayAs: today) }?.value ?? 0
    }

    /// Heutiges Aufwachen aus den Schlafdaten (Erinnerung nach dem Aufwachen); `nil` ohne Abgleich oder Daten.
    /// Bei gesperrtem iPhone sind Health-Daten nicht lesbar: Dann ebenfalls `nil`, die Ersatz-Uhrzeit greift.
    public func wakeUpToday() async -> Date? {
        guard isEnabled, store.isAvailable else { return nil }
        let date = now()
        let since = Calendar.current.startOfDay(for: date).addingTimeInterval(-12 * 3_600)
        let intervals = (try? await store.sleepIntervals(since: since)) ?? []
        return SleepNight.wakeUp(from: intervals, now: date)
    }

    /// Meldet neue Schlafdaten, auch im Hintergrund. Einmal beim Start aufrufen.
    public func observeSleep(_ onChange: @escaping @Sendable () async -> Void) {
        guard isEnabled, store.isAvailable else { return }
        store.observeSleep(onChange)
    }

    /// Fragt einmal nach, wenn `HealthKitStore.requestAuthorization` seit dem Einschalten neue Datentypen kennt.
    private func refreshAuthorizationIfNeeded() async {
        guard defaults.integer(forKey: Keys.authorizationVersion) < Self.authorizationVersion else { return }
        try? await store.requestAuthorization()
        defaults.set(Self.authorizationVersion, forKey: Keys.authorizationVersion)
    }

    /// Erhöhen, wenn `HealthKitStore.requestAuthorization` neue Datentypen anfragt.
    /// 3: Protein, Kalorien und Schlaf (Ernährung & Schlaf).
    /// 4: Puls und aktive Energie schreiben (Kopie am Gravity-Training, F1).
    /// 5: Herzfrequenzvariabilität (HRV) für die Bereitschaft.
    private static let authorizationVersion = 5

    /// Anzahl der Einträge, die noch nach Health geschrieben werden müssen.
    public func pendingCount() -> Int {
        ((try? pendingWorkouts().count) ?? 0) + ((try? pendingMeasurements().count) ?? 0)
    }

    // MARK: - Schreiben

    private var enabledSince: Date {
        defaults.object(forKey: Keys.enabledSince) as? Date ?? now()
    }

    func pendingWorkouts() throws -> [Workout] {
        let since = enabledSince
        let imported = WorkoutSource.imported.rawValue
        let descriptor = FetchDescriptor<Workout>(
            predicate: #Predicate<Workout> { workout in
                workout.endedAt != nil && workout.healthKitID == nil
                    && workout.startedAt >= since && workout.sourceRaw != imported
            },
            sortBy: [SortDescriptor(\.startedAt)]
        )
        return try context.fetch(descriptor)
    }

    func pendingMeasurements() throws -> [BodyMeasurement] {
        let since = enabledSince
        let descriptor = FetchDescriptor<BodyMeasurement>(
            predicate: #Predicate<BodyMeasurement> { $0.healthKitID == nil && $0.date >= since },
            sortBy: [SortDescriptor(\.date)]
        )
        return try context.fetch(descriptor).filter { HealthQuantityKind($0.kind) != nil }
    }

    private func writePendingWorkouts(errors: inout [String]) async {
        let workouts: [Workout]
        do {
            workouts = try pendingWorkouts()
        } catch {
            errors.append(error.localizedDescription)
            return
        }
        for workout in workouts {
            guard let end = workout.endedAt else { continue }
            if let settleDelay, now().timeIntervalSince(end) < settleDelay { continue }
            let measured = try? await store.metrics(from: workout.startedAt, to: end)
            let record = HealthWorkoutRecord(
                gravityID: workout.id,
                activity: Self.activity(of: workout),
                start: workout.startedAt,
                end: end,
                title: workout.title,
                activeEnergy: measured?.activeEnergy,
                heartRates: (try? await store.heartRateSamples(from: workout.startedAt, to: end)) ?? []
            )
            do {
                workout.healthKitID = try await store.save(record)
                try context.save()
            } catch {
                errors.append(error.localizedDescription)
            }
        }
    }

    private func writePendingMeasurements(errors: inout [String]) async {
        let pending: [BodyMeasurement]
        do {
            pending = try pendingMeasurements()
        } catch {
            errors.append(error.localizedDescription)
            return
        }
        for measurement in pending {
            guard let kind = HealthQuantityKind(measurement.kind) else { continue }
            do {
                measurement.healthKitID = try await store.save(
                    kind,
                    value: measurement.value,
                    date: measurement.date,
                    gravityID: measurement.id
                )
                try context.save()
            } catch {
                errors.append(error.localizedDescription)
            }
        }
    }

    /// Reines Cardio-Training, wenn alle Übungen Cardio sind; sonst Krafttraining.
    static func activity(of workout: Workout) -> HealthWorkoutRecord.Activity {
        let kinds = workout.orderedExercises.compactMap { $0.exercise?.kind }
        return !kinds.isEmpty && kinds.allSatisfy { $0 == .cardio } ? .cardio : .strength
    }

    // MARK: - Lesen

    private func importBodyWeights(errors: inout [String]) async {
        let fallback = now().addingTimeInterval(-TimeInterval(initialImportDays) * 86_400)
        let since = defaults.object(forKey: Keys.lastImport) as? Date ?? fallback
        do {
            let samples = try await store.samples(of: .bodyMass, since: since)
            for sample in samples where !sample.isFromGravity {
                guard try measurements.measurement(healthKitID: sample.healthID) == nil,
                      try !measurements.hasDuplicate(of: .bodyWeight, value: sample.value, at: sample.date)
                else { continue }
                try measurements.add(.bodyWeight, value: sample.value, at: sample.date, customName: nil, healthKitID: sample.healthID)
            }
            // Räumt doppelte Werte von früher auf (gleicher Wert zur gleichen Zeit aus zwei Apps).
            try measurements.removeDuplicates(of: .bodyWeight)
            // Etwas Überlappung, falls Health eine Probe mit älterem Datum nachträgt.
            let next = (samples.last?.date ?? since).addingTimeInterval(-86_400)
            defaults.set(max(next, since), forKey: Keys.lastImport)
        } catch {
            errors.append(error.localizedDescription)
        }
    }

    private enum Keys {
        static let enabled = "health.enabled"
        static let enabledSince = "health.enabledSince"
        static let lastSync = "health.lastSync"
        static let lastImport = "health.lastImport"
        static let authorizationVersion = "health.authorizationVersion"
    }
}
