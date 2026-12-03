import Foundation
import ProgressionEngine

/// Trainings-Voreinstellungen (SE-03): Standard-Pausen, Stange und verfügbare Hantelscheiben.
/// Gespeichert als JSON in `UserDefaults`.
public struct TrainingSettings: Codable, Hashable, Sendable {
    /// Scheiben einer Größe; `pairs == 0` heißt „nicht vorhanden“.
    public struct Plate: Codable, Hashable, Sendable, Identifiable {
        public var weight: Double
        public var pairs: Int

        public var id: Double { weight }

        public init(weight: Double, pairs: Int) {
            self.weight = weight
            self.pairs = pairs
        }
    }

    public static let storageKey = "settings.training"

    public var heavyCompoundRestSeconds = 180
    public var compoundRestSeconds = 120
    public var isolationRestSeconds = 90
    /// Gewicht der Langhantelstange in kg.
    public var barWeight: Double = 20
    public var plates: [Plate] = PlateStock.standard.map { Plate(weight: $0.weight, pairs: $0.pairs) }

    public init() {}

    public var restPolicy: SmartRestPolicy {
        SmartRestPolicy(
            heavyCompoundSeconds: heavyCompoundRestSeconds,
            compoundSeconds: compoundRestSeconds,
            isolationSeconds: isolationRestSeconds
        )
    }

    public var plateInventory: [PlateStock] {
        plates.filter { $0.pairs > 0 }.map { PlateStock(weight: $0.weight, pairs: $0.pairs) }
    }

    public static func load(from defaults: UserDefaults = .standard) -> TrainingSettings {
        guard let data = defaults.data(forKey: storageKey),
              let settings = try? JSONDecoder().decode(TrainingSettings.self, from: data)
        else { return TrainingSettings() }
        return settings
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
