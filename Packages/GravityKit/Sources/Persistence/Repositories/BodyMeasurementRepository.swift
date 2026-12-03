import Domain
import Foundation
import SwiftData

/// Lesen und Schreiben von Körperwerten (BO-01, BO-02).
@MainActor
public protocol BodyMeasurementRepository: AnyObject {
    /// - Parameters:
    ///   - customName: Name bei eigenen Maßen (`kind == .custom`), sonst ignoriert.
    ///   - healthKitID: ID der Apple-Health-Probe, wenn der Wert aus Health stammt.
    @discardableResult
    func add(
        _ kind: BodyMeasurementKind,
        value: Double,
        at date: Date,
        customName: String?,
        healthKitID: String?
    ) throws -> BodyMeasurement
    /// Der jüngste Wert einer Art, z. B. das aktuelle Körpergewicht für WO-09.
    func latest(_ kind: BodyMeasurementKind) throws -> BodyMeasurement?
    /// Alle Werte einer Art, älteste zuerst (für Trends und Charts).
    func measurements(of kind: BodyMeasurementKind) throws -> [BodyMeasurement]
    /// Alle Werte eines eigenen Maßes, älteste zuerst.
    func measurements(customName: String) throws -> [BodyMeasurement]
    /// Namen aller eigenen Maße, alphabetisch.
    func customNames() throws -> [String]
    /// Wert mit dieser Apple-Health-ID, verhindert doppelten Abgleich.
    func measurement(healthKitID: String) throws -> BodyMeasurement?
    func update(_ measurement: BodyMeasurement, value: Double, date: Date) throws
    func delete(_ measurement: BodyMeasurement) throws
}

public extension BodyMeasurementRepository {
    @discardableResult
    func add(_ kind: BodyMeasurementKind, value: Double, at date: Date) throws -> BodyMeasurement {
        try add(kind, value: value, at: date, customName: nil, healthKitID: nil)
    }
}

@MainActor
public final class SwiftDataBodyMeasurementRepository: BodyMeasurementRepository {
    private let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    public func add(
        _ kind: BodyMeasurementKind,
        value: Double,
        at date: Date,
        customName: String?,
        healthKitID: String?
    ) throws -> BodyMeasurement {
        let measurement = BodyMeasurement(kind: kind, value: value, date: date)
        if kind == .custom {
            measurement.customName = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        measurement.healthKitID = healthKitID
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

    public func measurements(customName: String) throws -> [BodyMeasurement] {
        try measurements(of: .custom).filter { $0.customName == customName }
    }

    public func customNames() throws -> [String] {
        let names = Set(try measurements(of: .custom).compactMap(\.customName).filter { !$0.isEmpty })
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    public func measurement(healthKitID: String) throws -> BodyMeasurement? {
        var descriptor = FetchDescriptor<BodyMeasurement>(
            predicate: #Predicate<BodyMeasurement> { $0.healthKitID == healthKitID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func update(_ measurement: BodyMeasurement, value: Double, date: Date) throws {
        measurement.value = value
        measurement.date = date
        try context.save()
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
