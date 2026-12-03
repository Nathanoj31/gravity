/// Muskelgruppen nach BO-05. Grundlage für Regeneration, Heatmap und Volumen pro Muskel.
public enum MuscleGroup: String, CaseIterable, Codable, Sendable {
    case chest
    case frontDelts
    case sideDelts
    case rearDelts
    case lats
    case upperBack
    case lowerBack
    case biceps
    case triceps
    case forearms
    case abs
    case quads
    case hamstrings
    case glutes
    case calves
    case adductors
    case abductors

    public var displayName: String {
        switch self {
        case .chest: "Brust"
        case .frontDelts: "Vordere Schulter"
        case .sideDelts: "Seitliche Schulter"
        case .rearDelts: "Hintere Schulter"
        case .lats: "Lats"
        case .upperBack: "Oberer Rücken/Trapez"
        case .lowerBack: "Unterer Rücken"
        case .biceps: "Bizeps"
        case .triceps: "Trizeps"
        case .forearms: "Unterarme"
        case .abs: "Bauch"
        case .quads: "Quads"
        case .hamstrings: "Beinbeuger"
        case .glutes: "Gesäß"
        case .calves: "Waden"
        case .adductors: "Adduktoren"
        case .abductors: "Abduktoren"
        }
    }

    public var region: BodyRegion {
        switch self {
        case .chest, .frontDelts, .sideDelts, .rearDelts, .lats, .upperBack, .biceps, .triceps, .forearms:
            .upperBody
        case .abs, .lowerBack:
            .core
        case .quads, .hamstrings, .glutes, .calves, .adductors, .abductors:
            .lowerBody
        }
    }

    /// Größe des Muskels; bestimmt später die Basis-Erholungszeit (Abschnitt 4.3).
    public var size: MuscleSize {
        switch self {
        case .chest, .lats, .upperBack, .quads, .hamstrings, .glutes:
            .large
        case .frontDelts, .sideDelts, .rearDelts, .lowerBack, .biceps, .triceps, .forearms,
             .abs, .calves, .adductors, .abductors:
            .small
        }
    }
}

public enum BodyRegion: String, CaseIterable, Codable, Sendable {
    case upperBody
    case core
    case lowerBody
}

public enum MuscleSize: String, CaseIterable, Codable, Sendable {
    case small
    case large
}

/// Rolle eines Muskels in einer Übung. Sekundäre Muskeln zählen halb (AN-04, Abschnitt 4.3).
public enum MuscleRole: String, CaseIterable, Codable, Sendable {
    case primary
    case secondary

    public var volumeFactor: Double {
        switch self {
        case .primary: 1.0
        case .secondary: 0.5
        }
    }
}
