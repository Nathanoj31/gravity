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
