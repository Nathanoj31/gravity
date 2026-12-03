import Foundation
import Persistence

// Backup-Datensätze für Körperwerte, Schmerznotizen, Ausrüstung und Importe.

struct BodyMeasurementRecord: Codable, Sendable, Equatable {
    var id: UUID
    var kind: String
    var value: Double
    var date: Date
    var customName: String?
    var healthKitID: String?

    init(_ model: BodyMeasurement) {
        id = model.id
        kind = model.kindRaw
        value = model.value
        date = model.date
        customName = model.customName
        healthKitID = model.healthKitID
    }

    func makeModel() -> BodyMeasurement {
        let model = BodyMeasurement(kind: .bodyWeight, value: value, date: date)
        model.id = id
        model.kindRaw = kind
        model.customName = customName
        model.healthKitID = healthKitID
        return model
    }
}

struct PainNoteRecord: Codable, Sendable, Equatable {
    var id: UUID
    var date: Date
    var muscle: String?
    var bodyArea: String?
    var severity: Int
    var text: String
    var isActive: Bool

    init(_ model: PainNote) {
        id = model.id
        date = model.date
        muscle = model.muscleRaw
        bodyArea = model.bodyArea
        severity = model.severity
        text = model.text
        isActive = model.isActive
    }

    func makeModel() -> PainNote {
        let model = PainNote(text: text, severity: .init(severity))
        model.id = id
        model.date = date
        model.muscleRaw = muscle
        model.bodyArea = bodyArea
        model.isActive = isActive
        return model
    }
}

struct PlateInventoryRecord: Codable, Sendable, Equatable {
    var id: UUID
    var plateWeight: Double
    var pairCount: Int

    init(_ model: PlateInventory) {
        id = model.id
        plateWeight = model.plateWeight
        pairCount = model.pairCount
    }

    func makeModel() -> PlateInventory {
        let model = PlateInventory(plateWeight: plateWeight, pairCount: pairCount)
        model.id = id
        return model
    }
}

struct BarProfileRecord: Codable, Sendable, Equatable {
    var id: UUID
    var name: String
    var weight: Double

    init(_ model: BarProfile) {
        id = model.id
        name = model.name
        weight = model.weight
    }

    func makeModel() -> BarProfile {
        let model = BarProfile(name: name, weight: weight)
        model.id = id
        return model
    }
}

struct ImportedItemRecord: Codable, Sendable, Equatable {
    var id: UUID
    var source: String
    var externalID: String
    var importedAt: Date

    init(_ model: ImportRecord) {
        id = model.id
        source = model.sourceRaw
        externalID = model.externalID
        importedAt = model.importedAt
    }

    func makeModel() -> ImportRecord {
        let model = ImportRecord(source: .appleHealth, externalID: externalID)
        model.id = id
        model.sourceRaw = source
        model.importedAt = importedAt
        return model
    }
}
