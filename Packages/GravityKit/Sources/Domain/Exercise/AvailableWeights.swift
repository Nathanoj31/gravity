import Foundation

/// Gewichte, die ein Gerät wirklich hat (EX-07): Steckgewicht, eigene Liste oder Scheiben.
///
/// Wischen auf dem Gewicht, „+ Gewicht“, Dropsets und der Hinweis auf unpassende Gewichte rechnen
/// nur mit diesen Stufen. Ohne feste Liste (`weights == nil`) ist jedes Vielfache von `step` erlaubt.
/// Alle Werte in Kilogramm.
public struct AvailableWeights: Hashable, Codable, Sendable {
    /// Erlaubte Gewichte aufsteigend, oder `nil` für „jedes Vielfache von `step`“.
    public let weights: [Double]?
    /// Schritt ohne feste Liste; bei fester Liste nur zur Orientierung (kleinster Abstand).
    public let step: Double

    private static let tolerance = 1e-6

    private init(weights: [Double]?, step: Double) {
        self.weights = weights
        self.step = step > 0 ? step : 2.5
    }

    /// Jedes Vielfache von `step`, z. B. ein Gerät, von dem nur der Schritt bekannt ist.
    public static func continuous(step: Double) -> Self {
        Self(weights: nil, step: step)
    }

    /// Eigene Liste, z. B. unregelmäßige Steckgewichte. Mit `addOn` kommt jede Stufe plus Zusatzgewicht dazu.
    public static func list(_ weights: [Double], addOn: Double? = nil) -> Self {
        var all = weights.filter { $0 >= 0 }
        if let addOn, addOn > 0 {
            all += all.map { $0 + addOn }
        }
        let sorted = deduplicated(all)
        guard !sorted.isEmpty else { return .continuous(step: 2.5) }
        let gaps = zip(sorted, sorted.dropFirst()).map { $1 - $0 }
        return Self(weights: sorted, step: gaps.min() ?? sorted[0])
    }

    /// Gleichmäßiges Steckgewicht von `minimum` bis `maximum` im Abstand `step`.
    public static func stack(minimum: Double, maximum: Double, step: Double, addOn: Double? = nil) -> Self {
        guard step > 0, maximum >= minimum else { return .continuous(step: step) }
        let count = Int(((maximum - minimum) / step + tolerance).rounded(.down))
        let weights = (0...min(count, 1_000)).map { minimum + Double($0) * step }
        return .list(weights, addOn: addOn)
    }

    /// Langhantel oder plate-loaded Gerät: Leergewicht plus jede Scheiben-Kombination, gleich auf beiden Seiten.
    /// - Parameter plates: Scheibengewicht und Anzahl Paare (je eine Scheibe pro Seite).
    public static func plates(base: Double, plates: [(weight: Double, pairs: Int)]) -> Self {
        // Gewichte in 0,05-kg-Einheiten (1/20 kg), damit sich Summen ohne Rundungsfehler vergleichen lassen.
        let unitsPerKilogram = 20.0
        var reachable: Set<Int> = [0]
        for plate in plates where plate.weight > 0 && plate.pairs > 0 {
            let size = Int((plate.weight * unitsPerKilogram).rounded())
            var next = reachable
            for sum in reachable {
                for count in 1...min(plate.pairs, 20) {
                    next.insert(sum + count * size)
                }
            }
            reachable = next
        }
        let totals = reachable.map { base + 2 * Double($0) / unitsPerKilogram }
        return .list(totals)
    }

    /// Ob das Gerät nur bestimmte Stufen hat.
    public var isFixed: Bool {
        weights != nil
    }

    /// Ob es das Gewicht an diesem Gerät gibt.
    public func contains(_ weight: Double) -> Bool {
        guard let weights else {
            let units = weight / step
            return weight >= -Self.tolerance && abs(units - units.rounded()) < 1e-4
        }
        return weights.contains { abs($0 - weight) < 1e-4 }
    }

    /// Nächstes erlaubtes Gewicht zu `weight`, bei Gleichstand das leichtere.
    public func nearest(to weight: Double) -> Double {
        let (below, above) = neighbors(of: weight)
        switch (below, above) {
        case let (below?, above?): return above - weight < weight - below ? above : below
        case let (below?, nil): return below
        case let (nil, above?): return above
        case (nil, nil): return weight
        }
    }

    /// Nächst leichteres und nächst schwereres erlaubtes Gewicht (ohne `weight` selbst).
    public func neighbors(of weight: Double) -> (below: Double?, above: Double?) {
        (previous(before: weight), next(after: weight))
    }

    /// Nächstes erlaubtes Gewicht über `weight`.
    public func next(after weight: Double) -> Double? {
        guard let weights else {
            let units = (weight / step + 1e-4).rounded(.down) + 1
            return max(units * step, 0)
        }
        return weights.first { $0 > weight + 1e-4 }
    }

    /// Nächstes erlaubtes Gewicht unter `weight`.
    public func previous(before weight: Double) -> Double? {
        guard let weights else {
            let units = (weight / step - 1e-4).rounded(.up) - 1
            return units >= 0 ? units * step : nil
        }
        return weights.last { $0 < weight - 1e-4 }
    }

    /// Geht `steps` Stufen weiter (negativ: zurück). Ohne Wert beginnt es beim kleinsten Gewicht bzw. beim Schritt.
    public func stepped(from weight: Double?, by steps: Int) -> Double {
        guard let weight else {
            return weights?.first ?? (steps > 0 ? step : 0)
        }
        var current = weight
        for _ in 0..<abs(steps) {
            let candidate = steps > 0 ? next(after: current) : previous(before: current)
            guard let candidate else { break }
            current = candidate
        }
        return current
    }

    /// Gewicht für einen Dropset: das schwerste erlaubte Gewicht höchstens `share` leichter als `weight`,
    /// mindestens aber eine Stufe darunter.
    public func dropped(from weight: Double, by share: Double) -> Double {
        let target = weight * (1 - share)
        let atOrBelow = contains(target) ? target : previous(before: target + 1e-4)
        let oneStepDown = previous(before: weight) ?? weight
        return min(atOrBelow ?? oneStepDown, oneStepDown)
    }

    /// Liest eine eigene Gewichtsliste wie „5 10 15 22,5“ oder „5; 10; 15“.
    public static func parseList(_ text: String) -> [Double] {
        let separators = CharacterSet(charactersIn: ";/").union(.whitespacesAndNewlines)
        let values = text.components(separatedBy: separators).compactMap { part -> Double? in
            let trimmed = part.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            guard !trimmed.isEmpty, let value = Double(trimmed), value >= 0 else { return nil }
            return value
        }
        return deduplicated(values)
    }

    /// Speicherform einer Liste: Kilogramm mit Punkt, durch „;“ getrennt.
    public static func storageString(_ weights: [Double]) -> String {
        deduplicated(weights).map { String($0) }.joined(separator: ";")
    }

    private static func deduplicated(_ weights: [Double]) -> [Double] {
        var result: [Double] = []
        for weight in weights.sorted() where result.last.map({ abs($0 - weight) > 1e-4 }) ?? true {
            result.append(weight)
        }
        return result
    }
}
