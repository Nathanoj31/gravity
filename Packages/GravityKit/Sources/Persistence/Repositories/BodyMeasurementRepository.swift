import Domain
import Foundation
import SwiftData

/// Lesen und Schreiben von Körperwerten (BO-01, BO-02).
@MainActor
public protocol BodyMeasurementRepository: AnyObject {
    @discardableResult
    func add(_ kind: BodyMeasurementKind, value: Double, at date: Date) throws -> BodyMeasurement
    /// Der jüngste Wert einer Art, z. B. das aktuelle Körpergewicht für WO-09.
    func latest(_ kind: BodyMeasurementKind) throws -> BodyMeasurement?
    /// Alle Werte einer Art, älteste zuerst (für Trends und Charts).
    func measurements(of kind: BodyMeasurementKind) throws -> [BodyMeasurement]
    func delete(_ measurement: BodyMeasurement) throws
}

@MainActor
public final class SwiftDataBodyMeasurementRepository: BodyMeasurementRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    public func add(_ kind: BodyMeasurementKind, value: Double, at date: Date) throws -> BodyMeasurement {
        let measurement = BodyMeasurement(kind: kind, value: value, date: date)
        context.insert(measurement)
        try context.save()
        return measurement
    }

    public func latest(_ kind: BodyMeasurementKind) throws -> BodyMeasurement? {
        var descriptor = descriptor(for: kind, order: .reverse)
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func measurements(of kind: BodyMeasurementKind) throws -> [BodyMeasurement] {
        try context.fetch(descriptor(for: kind, order: .forward))
    }

    public func delete(_ measurement: BodyMeasurement) throws {
        context.delete(measurement)
        try context.save()
    }

    private func descriptor(for kind: BodyMeasurementKind, order: SortOrder) -> FetchDescriptor<BodyMeasurement> {
        let kindRaw = kind.rawValue
        return FetchDescriptor<BodyMeasurement>(
            predicate: #Predicate<BodyMeasurement> { $0.kindRaw == kindRaw },
            sortBy: [SortDescriptor(\.date, order: order)]
        )
    }
}
