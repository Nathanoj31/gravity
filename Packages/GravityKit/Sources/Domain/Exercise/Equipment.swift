/// Gerätetyp einer Übung bzw. einer Geräte-Variante (EX-01, EX-07).
public enum Equipment: String, CaseIterable, Codable, Sendable {
    case barbell
    case dumbbell
    case cable
    case machine
    case plateLoaded
    case kettlebell
    case band
    case bodyweight
    case cardioMachine
    case other

    public var displayName: String {
        switch self {
        case .barbell: "Langhantel"
        case .dumbbell: "Kurzhantel"
        case .cable: "Kabelzug"
        case .machine: "Maschine"
        case .plateLoaded: "Plate-loaded"
        case .kettlebell: "Kettlebell"
        case .band: "Band"
        case .bodyweight: "Körpergewicht"
        case .cardioMachine: "Cardiogerät"
        case .other: "Sonstiges"
        }
    }
}
