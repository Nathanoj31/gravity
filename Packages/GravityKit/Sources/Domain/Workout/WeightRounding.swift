/// Rundet Gewichte auf den kleinsten Schritt eines Geräts.
public enum WeightRounding {
    public static func round(_ weight: Double, step: Double) -> Double {
        guard step > 0 else { return weight }
        return (weight / step).rounded() * step
    }

    public static func roundDown(_ weight: Double, step: Double) -> Double {
        guard step > 0 else { return weight }
        return (weight / step + 1e-9).rounded(.down) * step
    }
}
