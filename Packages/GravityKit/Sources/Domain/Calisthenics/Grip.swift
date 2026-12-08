/// Griffvariante eines Satzes, z. B. bei Klimmzügen oder Dips (CA-07).
///
/// Statt eigener Übungen je Griff wird der Griff am Satz gespeichert; Bestleistungen werden je Griff
/// getrennt geführt. `nil` am Satz bedeutet der übliche Standardgriff der Übung.
public enum Grip: String, CaseIterable, Codable, Sendable {
    case narrow
    case wide
    /// Untergriff (supiniert), z. B. Chin-ups.
    case underhand
    /// Handflächen zueinander.
    case neutral
    /// Handgelenk über der Stange, für Muscle-ups und Ringe.
    case falseGrip

    public var displayName: String {
        switch self {
        case .narrow: "Eng"
        case .wide: "Weit"
        case .underhand: "Kammgriff"
        case .neutral: "Neutralgriff"
        case .falseGrip: "Falscher Griff"
        }
    }

    /// Name für den Standardgriff (`nil`), damit Listen und Menüs ihn gleich benennen.
    public static let standardName = "Standardgriff"

    /// Anzeigename eines optionalen Griffs: `nil` ist der Standardgriff.
    public static func displayName(_ grip: Self?) -> String {
        grip?.displayName ?? standardName
    }
}
