import Domain
import Foundation
import SwiftData

extension SchemaV5 {
    /// Körperwert wie Gewicht, Körperfett oder Umfang (BO-01, BO-02).
    /// Gespeichert in der Einheit aus `BodyMeasurementKind.unit`.
    @Model
    public final class BodyMeasurement {
        public var id: UUID = UUID()
        public var kindRaw: String = BodyMeasurementKind.bodyWeight.rawValue
        public var value: Double = 0.0
        public var date: Date = Date.now
        /// Name bei eigenen Maßen (`kind == .custom`).
        public var customName: String?
        /// ID der Apple-Health-Probe, verhindert doppelten Abgleich.
        public var healthKitID: String?

        public init(kind: BodyMeasurementKind, value: Double, date: Date = .now) {
            self.kindRaw = kind.rawValue
            self.value = value
            self.date = date
        }

        public var kind: BodyMeasurementKind {
            get { BodyMeasurementKind(rawValue: kindRaw) ?? .custom }
            set { kindRaw = newValue.rawValue }
        }
    }

    /// Schmerz- oder Verletzungsnotiz (BO-06).
    @Model
    public final class PainNote {
        public var id: UUID = UUID()
        public var date: Date = Date.now
        public var muscleRaw: String?
        /// Freitext für Körperstellen ohne Muskelgruppe, z. B. „Knie links“.
        public var bodyArea: String?
        public var severity: Int = 1
        public var text: String = ""
        public var isActive: Bool = true

        public init(text: String, severity: PainSeverity, muscle: MuscleGroup? = nil) {
            self.text = text
            self.severity = severity.value
            self.muscleRaw = muscle?.rawValue
        }

        public var muscle: MuscleGroup? {
            get { muscleRaw.flatMap(MuscleGroup.init(rawValue:)) }
            set { muscleRaw = newValue?.rawValue }
        }
    }

    /// Verfügbare Hantelscheiben einer Größe (SE-03, WO-05).
    @Model
    public final class PlateInventory {
        public var id: UUID = UUID()
        /// Gewicht einer Scheibe in kg.
        public var plateWeight: Double = 0.0
        /// Anzahl Paare (je eine Scheibe pro Seite).
        public var pairCount: Int = 0

        public init(plateWeight: Double, pairCount: Int) {
            self.plateWeight = plateWeight
            self.pairCount = pairCount
        }
    }

    /// Verfügbare Stange, z. B. Olympia-Stange 20 kg (SE-03).
    @Model
    public final class BarProfile {
        public var id: UUID = UUID()
        public var name: String = ""
        /// Gewicht in kg.
        public var weight: Double = 20.0

        public init(name: String, weight: Double) {
            self.name = name
            self.weight = weight
        }
    }

    /// Merkt sich importierte Datensätze, damit Importe wiederholbar sind (DA-07).
    @Model
    public final class ImportRecord {
        public var id: UUID = UUID()
        public var sourceRaw: String = ImportSource.appleHealth.rawValue
        /// ID des Datensatzes in der Quelle.
        public var externalID: String = ""
        public var importedAt: Date = Date.now

        public init(source: ImportSource, externalID: String) {
            self.sourceRaw = source.rawValue
            self.externalID = externalID
        }

        public var source: ImportSource? {
            ImportSource(rawValue: sourceRaw)
        }
    }
}
