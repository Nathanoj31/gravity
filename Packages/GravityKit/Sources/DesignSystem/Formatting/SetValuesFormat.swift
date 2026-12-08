import Domain

/// Satzwerte als kurzer Text, z. B. „80 kg × 8 · RIR 2“, „+10 kg × 6“ oder „20:00 · 3,2 km“.
public enum SetValuesFormat {
    public static func describe(_ values: SetValues, kind: ExerciseKind, includesRIR: Bool = true) -> String {
        var text = main(values, kind: kind)
        if includesRIR, let rir = values.rir {
            text += " · RIR \(rir >= 4 ? "4+" : "\(rir)")"
        }
        return text
    }

    private static func main(_ values: SetValues, kind: ExerciseKind) -> String {
        // Teilwiederholungen hinter den vollen Wdh., z. B. „8+2“.
        let partial = values.partialReps.map { "+\($0)" } ?? ""
        let reps = values.reps.map { "\($0)\(partial)" } ?? "–"
        switch kind {
        case .weightReps:
            return "\(values.weight.map { GravityFormat.weight($0) } ?? "–") × \(reps)"
        case .bodyweight:
            // Mit Weste oder Band wie die Übungen mit Zusatz bzw. Unterstützung (CA-04, CA-06).
            if let added = values.addedWeight, added > 0 { return "+\(GravityFormat.weight(added)) × \(reps)" }
            if let assist = values.assistWeight, assist > 0 { return "−\(GravityFormat.weight(assist)) × \(reps)" }
            return "\(reps) Wdh."
        case .weightedBodyweight:
            return "+\(GravityFormat.weight(values.addedWeight ?? 0)) × \(reps)"
        case .assistedBodyweight:
            return "−\(GravityFormat.weight(values.assistWeight ?? 0)) × \(reps)"
        case .duration:
            return values.durationSeconds.map(GravityFormat.clock) ?? "–"
        case .cardio:
            let parts = [values.durationSeconds.map(GravityFormat.clock), values.distanceMeters.map { GravityFormat.distance($0) }]
            let text = parts.compactMap { $0 }.joined(separator: " · ")
            return text.isEmpty ? "–" : text
        }
    }
}
