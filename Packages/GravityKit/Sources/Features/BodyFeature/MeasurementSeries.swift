import DesignSystem
import Domain
import Persistence

/// Eine Messreihe: eine feste Art oder ein eigenes Maß mit Namen (BO-01, BO-02).
enum MeasurementSeries: Hashable, Identifiable {
    case kind(BodyMeasurementKind)
    case custom(String)

    var id: Self { self }

    var title: String {
        switch self {
        case .kind(let kind): kind.displayName
        case .custom(let name): name
        }
    }

    var kind: BodyMeasurementKind {
        switch self {
        case .kind(let kind): kind
        case .custom: .custom
        }
    }

    var customName: String? {
        if case .custom(let name) = self { return name }
        return nil
    }

    /// Feste Umfänge in der Reihenfolge der Anforderungen (BO-02).
    static let circumferences: [MeasurementSeries] = {
        let kinds: [BodyMeasurementKind] = [
            .chest, .waist, .hips, .armLeft, .armRight, .thighLeft, .thighRight, .calfLeft, .calfRight, .neck, .shoulders,
        ]
        return kinds.map { .kind($0) }
    }()

    func contains(_ measurement: BodyMeasurement) -> Bool {
        switch self {
        case .kind(let kind): measurement.kind == kind
        case .custom(let name): measurement.kind == .custom && measurement.customName == name
        }
    }

    /// Wert mit Einheit, z. B. `82,4 kg`, `18,5 %` oder `84 cm`.
    func format(_ value: Double) -> String {
        Self.format(value, unit: kind.unit)
    }

    static func format(_ value: Double, unit: BodyMeasurementUnit) -> String {
        switch unit {
        case .kilograms: GravityFormat.weight(value)
        case .percent: "\(GravityFormat.number(value, maxFractionDigits: 1)) %"
        case .centimeters: "\(GravityFormat.number(value, maxFractionDigits: 1)) cm"
        }
    }

    /// Einheit für Eingabefelder, z. B. `kg`, `lb`, `%` oder `cm`.
    var unitSymbol: String {
        switch kind.unit {
        case .kilograms: GravityUnits.weight.symbol
        case .percent: "%"
        case .centimeters: "cm"
        }
    }

    /// Faktor von der gespeicherten Einheit (kg) zur eingegebenen; Gewicht folgt der Einstellung (SE-01).
    var displayFactor: Double {
        kind.unit == .kilograms ? GravityUnits.weight.perKilogram : 1
    }

    /// Veränderung mit Vorzeichen, z. B. `−0,4 kg`.
    func formatChange(_ value: Double) -> String {
        let sign = value > 0 ? "+" : value < 0 ? "−" : "±"
        return sign + format(abs(value))
    }
}
