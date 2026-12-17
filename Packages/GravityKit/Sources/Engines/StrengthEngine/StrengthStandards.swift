import Domain
import Foundation

/// Kraft-Level (AN-19): Einordnung des geschätzten 1RM einer Grundübung im Verhältnis zum Körpergewicht.
///
/// Richtwerte angelehnt an verbreitete Kraftstandards (z. B. Strength Level, Symmetric Strength) als Vielfaches
/// des Körpergewichts. Bei Körpergewichtsübungen zählt die Gesamtlast (Körpergewicht + Zusatz − Hilfe, CA-03).
/// Die Werte sind grobe Richtwerte und keine Messung.
public enum StrengthLift: String, CaseIterable, Sendable {
    case benchPress
    case squat
    case deadlift
    case overheadPress
    case barbellRow
    case pullUp
    case chinUp
    case dip

    /// Schwellen in Vielfachen des Körpergewichts für den Beginn von Anfänger, Fortgeschritten, Stark und Elite.
    /// Darunter gilt „Einsteiger“.
    func thresholds(for sex: HealthSex?) -> [Double] {
        let isFemale = sex == .female
        switch self {
        case .benchPress: return isFemale ? [0.5, 0.75, 1.0, 1.4] : [0.75, 1.0, 1.5, 2.0]
        case .squat: return isFemale ? [0.75, 1.25, 1.5, 2.0] : [1.25, 1.5, 2.25, 2.75]
        case .deadlift: return isFemale ? [1.0, 1.25, 1.75, 2.4] : [1.5, 2.0, 2.5, 3.0]
        case .overheadPress: return isFemale ? [0.35, 0.5, 0.75, 1.0] : [0.55, 0.8, 1.05, 1.35]
        case .barbellRow: return isFemale ? [0.4, 0.65, 0.9, 1.2] : [0.75, 1.0, 1.5, 1.75]
        // Gesamtlast-1RM: 1,27 × KG entspricht etwa 8 sauberen Wiederholungen ohne Zusatz.
        case .pullUp: return isFemale ? [0.9, 1.05, 1.25, 1.5] : [1.1, 1.3, 1.55, 1.85]
        case .chinUp: return isFemale ? [0.95, 1.1, 1.3, 1.55] : [1.15, 1.35, 1.6, 1.9]
        case .dip: return isFemale ? [0.95, 1.15, 1.4, 1.7] : [1.2, 1.45, 1.75, 2.05]
        }
    }

    /// Erkennt die Grundübung am Namen (Grundliste und gängige Schreibweisen); `nil` für alle anderen Übungen.
    public static func matching(name: String) -> StrengthLift? {
        let normalized = TextSearch.normalized(name).trimmingCharacters(in: .whitespaces)
        return aliases.first { _, names in names.contains(normalized) }?.key
    }

    private static let aliases: [StrengthLift: Set<String>] = [
        .benchPress: ["bankdrucken", "bankdrucken langhantel", "bench press", "flachbankdrucken"],
        .squat: ["kniebeugen", "kniebeuge", "squat", "squats", "kniebeugen langhantel"],
        .deadlift: ["kreuzheben", "deadlift", "kreuzheben langhantel"],
        .overheadPress: ["schulterdrucken langhantel", "military press", "overhead press", "nackendrucken", "schulterdrucken stehend"],
        .barbellRow: ["langhantelrudern", "barbell row", "vorgebeugtes rudern"],
        .pullUp: ["klimmzuge", "klimmzug", "pull-ups", "pull ups", "pullups"],
        .chinUp: ["chin-ups", "chin ups", "klimmzuge untergriff", "klimmzuge im untergriff"],
        .dip: ["dips", "barrenstutz", "dips am barren"],
    ]
}

/// Stufe im Kraft-Level, von „Einsteiger“ bis „Elite“.
public enum StrengthLevel: Int, CaseIterable, Comparable, Sendable {
    case newcomer
    case beginner
    case intermediate
    case strong
    case elite

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .newcomer: "Einsteiger"
        case .beginner: "Anfänger"
        case .intermediate: "Fortgeschritten"
        case .strong: "Stark"
        case .elite: "Elite"
        }
    }

    /// Kurzform für die Skala unter dem Level.
    public var shortName: String {
        self == .intermediate ? "Fortgeschr." : displayName
    }
}

/// Ergebnis der Einordnung für eine Übung.
public struct StrengthRating: Hashable, Sendable {
    public var level: StrengthLevel
    /// Position auf der Skala von 0 (Anfang „Einsteiger“) bis 5 (Ende „Elite“), für die Markierung.
    public var position: Double
    /// 1RM bzw. Gesamtlast-1RM pro kg Körpergewicht.
    public var ratio: Double
    /// Fehlendes 1RM in kg bis zur nächsten Stufe; `nil` bei Elite.
    public var toNextLevel: Double?

    public var nextLevel: StrengthLevel? {
        StrengthLevel(rawValue: level.rawValue + 1)
    }
}

public extension StrengthLift {
    /// Ordnet ein geschätztes 1RM (bei Körpergewichtsübungen die Gesamtlast) ein. `nil` ohne gültige Werte.
    func rating(oneRepMax: Double, bodyWeight: Double, sex: HealthSex? = .male) -> StrengthRating? {
        guard oneRepMax > 0, bodyWeight > 0 else { return nil }
        let ratio = oneRepMax / bodyWeight
        let marks = thresholds(for: sex)
        let index = marks.lastIndex { ratio >= $0 }.map { $0 + 1 } ?? 0
        guard let level = StrengthLevel(rawValue: index) else { return nil }
        // Jede Stufe ist eine Einheit breit. Einsteiger beginnt bei 0 × KG, Elite endet bei der Elite-Schwelle + 25 %.
        let lower = index == 0 ? 0 : marks[index - 1]
        let upper = index < marks.count ? marks[index] : marks[marks.count - 1] * 1.25
        let fraction = min(max((ratio - lower) / max(upper - lower, 0.01), 0), 0.999)
        let toNext = index < marks.count ? max(marks[index] * bodyWeight - oneRepMax, 0) : nil
        return StrengthRating(level: level, position: Double(index) + fraction, ratio: ratio, toNextLevel: toNext)
    }
}

public extension StrengthLift {
    /// Saubere Wdh. ohne Zusatzgewicht, deren geschätztes 1RM (Epley mit Gesamtlast = Körpergewicht) die
    /// Schwelle von `level` erreicht. `nil`, wenn dafür mehr als `maxReps` Wdh. nötig wären oder die Stufe
    /// keine Schwelle hat. Bei Klimmzügen zeigt das z. B. „12 Klimmzüge bis Stark“ statt kg.
    func repsAtBodyweight(for level: StrengthLevel, bodyWeight: Double, sex: HealthSex? = .male, maxReps: Int = 30) -> Int? {
        let marks = thresholds(for: sex)
        let index = level.rawValue - 1
        guard bodyWeight > 0, marks.indices.contains(index) else { return nil }
        let ratio = marks[index]
        if ratio <= 1 { return 1 }
        // Kleiner Abzug gegen Rundungsfehler: 30 × 0,3 ergibt sonst 9,000…01 und damit 10.
        let reps = Int((30 * (ratio - 1) - 1e-9).rounded(.up))
        return reps <= maxReps ? max(reps, 1) : nil
    }
}
