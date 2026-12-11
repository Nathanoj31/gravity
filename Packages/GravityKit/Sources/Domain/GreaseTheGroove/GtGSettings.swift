import Foundation

/// Einstellungen für Grease the Groove (GtG): welche Übung, wie viele Sätze am Tag, wie viele Wiederholungen je Satz.
///
/// Gespeichert als JSON in `UserDefaults` (`storageKey`), damit Views sie per `@AppStorage` beobachten können.
/// Widget, Watch und Live Activity bekommen eine Kopie über die App Group bzw. WatchConnectivity.
/// Die Erinnerungs-Uhrzeiten gehören nicht hierher, sondern zu den Erinnerungen.
public struct GtGSettings: Hashable, Codable, Sendable {
    public static let storageKey = "gtg.settings"

    /// GtG überhaupt zeigen (Home-Kachel, Watch). Aus: Widgets und Live Activity bitten ums Einschalten.
    public var isEnabled: Bool
    /// Gewählte Übung (`Exercise.id`); `nil`, solange keine gewählt ist.
    public var exerciseID: UUID?
    /// Anzeigename der Übung, damit Widget und Watch ihn ohne Datenbank zeigen können.
    public var exerciseName: String
    /// Tagesziel in Sätzen, mindestens 1.
    public var setsPerDay: Int
    /// Wiederholungen je Satz, mindestens 1.
    public var repsPerSet: Int
    /// Live Activity nach einem „+1“ kurz auf dem Sperrbildschirm zeigen. Standard aus: Jonathan will sie nicht
    /// dauerhaft sehen; GtG läuft dann nur über Home, Widgets und Watch.
    public var showsLiveActivity: Bool

    public init(
        isEnabled: Bool = true,
        exerciseID: UUID? = nil,
        exerciseName: String = String(localized: "Klimmzüge"),
        setsPerDay: Int = 5,
        repsPerSet: Int = 5,
        showsLiveActivity: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.exerciseID = exerciseID
        self.exerciseName = exerciseName
        self.setsPerDay = max(1, setsPerDay)
        self.repsPerSet = max(1, repsPerSet)
        self.showsLiveActivity = showsLiveActivity
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, exerciseID, exerciseName, setsPerDay, repsPerSet, showsLiveActivity
    }

    /// Ältere gespeicherte Stände ohne `showsLiveActivity` bleiben lesbar (dann aus).
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decode(Bool.self, forKey: .isEnabled),
            exerciseID: try container.decodeIfPresent(UUID.self, forKey: .exerciseID),
            exerciseName: try container.decode(String.self, forKey: .exerciseName),
            setsPerDay: try container.decode(Int.self, forKey: .setsPerDay),
            repsPerSet: try container.decode(Int.self, forKey: .repsPerSet),
            showsLiveActivity: try container.decodeIfPresent(Bool.self, forKey: .showsLiveActivity) ?? false
        )
    }

    /// Erlaubter Bereich für das Tagesziel.
    public static let setsRange = 1...20
    /// Erlaubter Bereich für die Wiederholungen je Satz.
    public static let repsRange = 1...50

    public static let standard = GtGSettings()

    // MARK: Speichern

    /// Liest den gespeicherten Stand; ohne Eintrag oder bei kaputten Daten der Standard.
    public init(data: Data) {
        self = (try? JSONDecoder().decode(GtGSettings.self, from: data)) ?? .standard
    }

    public var data: Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    public static func load(from defaults: UserDefaults = .standard) -> GtGSettings {
        defaults.data(forKey: storageKey).map(GtGSettings.init(data:)) ?? .standard
    }

    public func save(to defaults: UserDefaults = .standard) {
        defaults.set(data, forKey: Self.storageKey)
    }
}

/// Stand eines GtG-Tages: wie viele Sätze geschafft sind und wann.
public struct GtGProgress: Hashable, Sendable {
    /// Zeitpunkte der heutigen GtG-Sätze, aufsteigend.
    public let setTimes: [Date]
    /// Tagesziel in Sätzen.
    public let target: Int
    /// Summe der Wiederholungen der heutigen Sätze.
    public let totalReps: Int

    public init(setTimes: [Date], target: Int, totalReps: Int) {
        self.setTimes = setTimes.sorted()
        self.target = max(1, target)
        self.totalReps = totalReps
    }

    public var done: Int { setTimes.count }
    public var isComplete: Bool { done >= target }
    /// Anteil 0…1 für Ring oder Balken, gekappt bei 1.
    public var fraction: Double { min(1, Double(done) / Double(target)) }
    public var remaining: Int { max(0, target - done) }
    public var lastSetTime: Date? { setTimes.last }

    /// Rechnet den Stand eines Tages aus beliebigen Sätzen: nur die, die am selben Kalendertag wie `day` liegen.
    public static func on(
        _ day: Date,
        sets: [(date: Date, reps: Int)],
        settings: GtGSettings,
        calendar: Calendar = .current
    ) -> GtGProgress {
        let today = sets.filter { calendar.isDate($0.date, inSameDayAs: day) }
        return GtGProgress(
            setTimes: today.map(\.date),
            target: settings.setsPerDay,
            totalReps: today.reduce(0) { $0 + $1.reps }
        )
    }

    public static func empty(_ settings: GtGSettings) -> GtGProgress {
        GtGProgress(setTimes: [], target: settings.setsPerDay, totalReps: 0)
    }
}
