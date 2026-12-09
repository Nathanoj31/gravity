import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Texte für Sätze und Vorschlags-Chips im Training.
enum SetText {
    static func describe(_ values: SetValues, kind: ExerciseKind) -> String {
        SetValuesFormat.describe(values, kind: kind)
    }

    /// Titel eines Vorschlags-Chips (WO-04).
    static func chipTitle(_ suggestion: SetSuggestion, kind: ExerciseKind) -> String {
        switch suggestion.kind {
        case .lastTime: String(localized: "Letztes Mal \(SetValuesFormat.describe(suggestion.values, kind: kind, includesRIR: false))")
        case .previousSet: String(localized: "Wie vorher \(SetValuesFormat.describe(suggestion.values, kind: kind, includesRIR: false))")
        case .addWeight(let step):
            kind == .assistedBodyweight
                ? String(localized: "−\(GravityFormat.weight(step)) Hilfe")
                : "+\(GravityFormat.weight(step))"
        case .addRep: String(localized: "+1 Wdh.")
        }
    }

    /// Unterschied zum letzten Mal mit Vorzeichen: „+2,5 kg“, „−1 Wdh.“, „−2,5 kg Hilfe“, „+5 s“.
    static func delta(_ comparison: SetComparison) -> String {
        switch comparison {
        case .load(let kilograms):
            sign(kilograms) + GravityFormat.weight(abs(kilograms))
        case .assist(let kilograms):
            String(localized: "\(sign(kilograms))\(GravityFormat.weight(abs(kilograms))) Hilfe")
        case .reps(let reps):
            String(localized: "\(sign(Double(reps)))\(abs(reps)) Wdh.")
        case .seconds(let seconds):
            "\(sign(Double(seconds)))\(abs(seconds)) s"
        }
    }

    private static func sign(_ value: Double) -> String {
        value < 0 ? "−" : "+"
    }

    static func chipIcon(_ suggestion: SetSuggestion) -> String? {
        switch suggestion.kind {
        case .lastTime: "clock.arrow.circlepath"
        case .previousSet: "arrow.turn.left.down"
        case .addWeight, .addRep: nil
        }
    }
}

extension SetType {
    /// Kurzzeichen im Satz-Abzeichen.
    var badge: String? {
        switch self {
        case .working: nil
        case .warmup: "A"
        case .drop: "D"
        case .failure: "V"
        case .maxTest: "T"
        }
    }

    var tint: Color {
        switch self {
        case .working: GravityColor.textSecondary
        case .warmup: GravityColor.Status.warning
        case .drop: GravityColor.cardio
        case .failure: GravityColor.Status.alert
        case .maxTest: GravityColor.highlight
        }
    }
}
