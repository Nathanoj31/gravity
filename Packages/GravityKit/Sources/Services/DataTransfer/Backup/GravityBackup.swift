import Domain
import Foundation

/// Vollständiges Backup aller Gravity-Daten als JSON (DA-08).
///
/// Aufbau: Kopfdaten plus je eine flache Liste pro Datenmodell. Beziehungen stehen als UUID
/// in den Datensätzen, so bleibt die Datei lesbar und unabhängig von SwiftData.
///
/// **Versionierung:** `formatVersion` steigt nur bei inkompatiblen Änderungen. Neue Felder oder
/// Listen kommen als Optional dazu; ältere Backups lassen sich dann weiter einlesen.
struct GravityBackup: Codable, Sendable, Equatable {
    static let format = "gravity-backup"
    static let currentFormatVersion = 1

    var format: String = Self.format
    var formatVersion: Int = Self.currentFormatVersion
    var createdAt: Date
    var appVersion: String

    var exercises: [ExerciseRecord] = []
    var exerciseVariants: [ExerciseVariantRecord] = []
    var muscleTargets: [MuscleTargetRecord] = []
    var exerciseNotes: [ExerciseNoteRecord] = []
    var exerciseAlternatives: [ExerciseAlternativeRecord] = []
    var plans: [PlanRecord] = []
    var planDays: [PlanDayRecord] = []
    var planExercises: [PlanExerciseRecord] = []
    var plannedSets: [PlannedSetRecord] = []
    var mesocycles: [MesocycleRecord] = []
    var mesocycleWeeks: [MesocycleWeekRecord] = []
    var workoutTemplates: [WorkoutTemplateRecord] = []
    var workouts: [WorkoutRecord] = []
    var workoutExercises: [WorkoutExerciseRecord] = []
    var setEntries: [SetEntryRecord] = []
    var bodyMeasurements: [BodyMeasurementRecord] = []
    var painNotes: [PainNoteRecord] = []
    var plateInventory: [PlateInventoryRecord] = []
    var barProfiles: [BarProfileRecord] = []
    var importRecords: [ImportedItemRecord] = []
    /// Ziele mit Prognose (AN-17) liegen in den Einstellungen statt in der Datenbank.
    /// `nil` in älteren Backups: Beim Einspielen bleiben die vorhandenen Ziele dann stehen.
    var goals: [TrainingGoal]?

    init(createdAt: Date, appVersion: String) {
        self.createdAt = createdAt
        self.appVersion = appVersion
    }

    var summary: BackupSummary {
        BackupSummary(
            createdAt: createdAt,
            appVersion: appVersion,
            workoutCount: workouts.count,
            setCount: setEntries.count,
            exerciseCount: exercises.count,
            bodyMeasurementCount: bodyMeasurements.count,
            planCount: plans.count
        )
    }
}

// MARK: - Kodierung

extension GravityBackup {
    /// Fehlende Listen gelten als leer. So bleiben Backups lesbar, wenn später Modelle dazukommen.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        format = try container.decode(String.self, forKey: .format)
        formatVersion = try container.decode(Int.self, forKey: .formatVersion)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        appVersion = try container.decodeIfPresent(String.self, forKey: .appVersion) ?? ""

        func list<Record: Decodable>(_ key: CodingKeys) throws -> [Record] {
            try container.decodeIfPresent([Record].self, forKey: key) ?? []
        }
        exercises = try list(.exercises)
        exerciseVariants = try list(.exerciseVariants)
        muscleTargets = try list(.muscleTargets)
        exerciseNotes = try list(.exerciseNotes)
        exerciseAlternatives = try list(.exerciseAlternatives)
        plans = try list(.plans)
        planDays = try list(.planDays)
        planExercises = try list(.planExercises)
        plannedSets = try list(.plannedSets)
        mesocycles = try list(.mesocycles)
        mesocycleWeeks = try list(.mesocycleWeeks)
        workoutTemplates = try list(.workoutTemplates)
        workouts = try list(.workouts)
        workoutExercises = try list(.workoutExercises)
        setEntries = try list(.setEntries)
        bodyMeasurements = try list(.bodyMeasurements)
        painNotes = try list(.painNotes)
        plateInventory = try list(.plateInventory)
        barProfiles = try list(.barProfiles)
        importRecords = try list(.importRecords)
        goals = try container.decodeIfPresent([TrainingGoal].self, forKey: .goals)
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = BackupDateCoding.encoding
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    /// Liest ein Backup und prüft Format und Version, bevor irgendetwas verändert wird.
    static func decode(_ data: Data) throws(BackupError) -> GravityBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = BackupDateCoding.decoding

        let header: Header
        do {
            header = try decoder.decode(Header.self, from: data)
        } catch {
            throw .notABackup
        }
        guard header.format == format else { throw .notABackup }
        guard header.formatVersion <= currentFormatVersion else {
            throw .newerVersion(header.formatVersion)
        }

        do {
            return try decoder.decode(GravityBackup.self, from: data)
        } catch {
            throw .damaged(String(describing: error))
        }
    }

    private struct Header: Decodable {
        var format: String
        var formatVersion: Int
    }
}

/// Kurzüberblick über ein Backup, z. B. zur Bestätigung vor dem Wiederherstellen.
public struct BackupSummary: Sendable, Equatable {
    public let createdAt: Date
    public let appVersion: String
    public let workoutCount: Int
    public let setCount: Int
    public let exerciseCount: Int
    public let bodyMeasurementCount: Int
    public let planCount: Int
}

public enum BackupError: LocalizedError, Equatable {
    case notABackup
    case newerVersion(Int)
    case damaged(String)
    case workoutRunning

    public var errorDescription: String? {
        switch self {
        case .notABackup:
            "Die Datei ist kein Gravity-Backup."
        case .newerVersion(let version):
            "Das Backup stammt aus einer neueren Gravity-Version (Format \(version)). Bitte zuerst die App aktualisieren."
        case .damaged(let detail):
            "Das Backup ist beschädigt und wurde nicht eingespielt. (\(detail))"
        case .workoutRunning:
            "Beende zuerst das laufende Training, dann kannst du ein Backup einspielen oder Daten löschen."
        }
    }
}

/// Gemeinsame Eigenschaft aller Datensätze: die UUID des gespeicherten Objekts.
protocol BackupRecord: Codable, Sendable {
    var id: UUID { get }
}

extension ExerciseRecord: BackupRecord {}
extension ExerciseVariantRecord: BackupRecord {}
extension MuscleTargetRecord: BackupRecord {}
extension ExerciseNoteRecord: BackupRecord {}
extension ExerciseAlternativeRecord: BackupRecord {}
extension PlanRecord: BackupRecord {}
extension PlanDayRecord: BackupRecord {}
extension PlanExerciseRecord: BackupRecord {}
extension PlannedSetRecord: BackupRecord {}
extension MesocycleRecord: BackupRecord {}
extension MesocycleWeekRecord: BackupRecord {}
extension WorkoutTemplateRecord: BackupRecord {}
extension WorkoutRecord: BackupRecord {}
extension WorkoutExerciseRecord: BackupRecord {}
extension SetEntryRecord: BackupRecord {}
extension BodyMeasurementRecord: BackupRecord {}
extension PainNoteRecord: BackupRecord {}
extension PlateInventoryRecord: BackupRecord {}
extension BarProfileRecord: BackupRecord {}
extension ImportedItemRecord: BackupRecord {}
