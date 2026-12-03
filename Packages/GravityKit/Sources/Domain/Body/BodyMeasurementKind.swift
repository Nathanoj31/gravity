/// Art eines Körperwerts (BO-01, BO-02).
public enum BodyMeasurementKind: String, CaseIterable, Codable, Sendable {
    case bodyWeight
    case bodyFat
    case chest
    case waist
    case hips
    case armLeft
    case armRight
    case thighLeft
    case thighRight
    case calfLeft
    case calfRight
    case neck
    case shoulders
    /// Eigenes Maß; der Name steht dann am Messwert.
    case custom

    public var displayName: String {
        switch self {
        case .bodyWeight: "Körpergewicht"
        case .bodyFat: "Körperfett"
        case .chest: "Brust"
        case .waist: "Taille"
        case .hips: "Hüfte"
        case .armLeft: "Arm links"
        case .armRight: "Arm rechts"
        case .thighLeft: "Oberschenkel links"
        case .thighRight: "Oberschenkel rechts"
        case .calfLeft: "Wade links"
        case .calfRight: "Wade rechts"
        case .neck: "Nacken"
        case .shoulders: "Schultern"
        case .custom: "Eigenes Maß"
        }
    }

    public var unit: BodyMeasurementUnit {
        switch self {
        case .bodyWeight: .kilograms
        case .bodyFat: .percent
        case .chest, .waist, .hips, .armLeft, .armRight, .thighLeft, .thighRight,
             .calfLeft, .calfRight, .neck, .shoulders, .custom:
            .centimeters
        }
    }
}

/// Speichereinheit eines Körperwerts.
public enum BodyMeasurementUnit: String, Codable, Sendable {
    case kilograms
    case percent
    case centimeters
}
