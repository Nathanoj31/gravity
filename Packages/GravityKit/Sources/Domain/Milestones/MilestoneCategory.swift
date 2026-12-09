/// Bereich eines Abzeichens, für die Gruppierung in der Übersicht (AN-16).
public enum MilestoneCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case trainings
    case consistency
    case volume
    case records
    case skills

    public var id: Self { self }

    public var title: String {
        switch self {
        case .trainings: "Trainings"
        case .consistency: "Regelmäßigkeit"
        case .volume: "Volumen"
        case .records: "Bestleistungen"
        case .skills: "Skills"
        }
    }
}
