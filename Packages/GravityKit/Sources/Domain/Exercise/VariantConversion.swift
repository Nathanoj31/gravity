/// Umrechnung eines Geräts auf die Referenz-Variante einer Übung (EX-06):
/// `normiert = gewicht × Faktor + Versatz`.
///
/// Damit werden Verlauf und 1RM über verschiedene Geräte hinweg vergleichbar.
public struct VariantConversion: Hashable, Codable, Sendable {
    public static let identity = VariantConversion(factor: 1, offset: 0)

    public var factor: Double
    public var offset: Double

    public init(factor: Double, offset: Double = 0) {
        self.factor = factor
        self.offset = offset
    }

    /// Gewicht auf diesem Gerät → Gewicht der Referenz-Variante.
    public func normalized(_ weight: Double) -> Double {
        weight * factor + offset
    }

    /// Gewicht der Referenz-Variante → Gewicht auf diesem Gerät.
    public func denormalized(_ referenceWeight: Double) -> Double {
        guard factor != 0 else { return referenceWeight }
        return (referenceWeight - offset) / factor
    }

    /// Kalibrierung per Vergleichssatz: gleiche Wdh. und gleiche Anstrengung auf beiden Geräten.
    /// Mit zwei Vergleichspaaren werden Faktor und Versatz bestimmt, mit einem nur der Faktor.
    public static func calibrated(pairs: [(variant: Double, reference: Double)]) -> VariantConversion? {
        let valid = pairs.filter { $0.variant > 0 && $0.reference > 0 }
        guard let low = valid.min(by: { $0.variant < $1.variant }),
              let high = valid.max(by: { $0.variant < $1.variant }) else { return nil }
        guard high.variant > low.variant else {
            return VariantConversion(factor: low.reference / low.variant)
        }
        let factor = (high.reference - low.reference) / (high.variant - low.variant)
        return VariantConversion(factor: factor, offset: low.reference - factor * low.variant)
    }
}
