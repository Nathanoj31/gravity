/// Datenpunkt für die Mini-Charts. Die Position ergibt sich aus der Reihenfolge der Werte.
struct ChartPoint: Identifiable, Equatable {
    let index: Int
    let value: Double

    var id: Int { index }

    static func indexed(_ values: [Double]) -> [ChartPoint] {
        values.enumerated().map { ChartPoint(index: $0.offset, value: $0.element) }
    }

    /// Wertebereich mit etwas Luft oben und unten, damit Linien nicht am Rand kleben.
    /// - Parameter bottomFraction: eigene Luft unten, z. B. damit die Fläche unter einer Linie sichtbar bleibt;
    ///   ohne Angabe wie oben.
    static func paddedDomain(
        _ points: [ChartPoint],
        paddingFraction: Double = 0.15,
        bottomFraction: Double? = nil
    ) -> ClosedRange<Double> {
        let values = points.map(\.value)
        guard let minimum = values.min(), let maximum = values.max() else { return 0...1 }
        let span = maximum - minimum
        let unit = span > 0 ? span : max(abs(maximum) * 0.05, 1) / paddingFraction
        return (minimum - unit * (bottomFraction ?? paddingFraction))...(maximum + unit * paddingFraction)
    }
}
