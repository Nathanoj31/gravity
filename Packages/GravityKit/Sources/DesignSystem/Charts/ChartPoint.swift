/// Datenpunkt für die Mini-Charts. Die Position ergibt sich aus der Reihenfolge der Werte.
struct ChartPoint: Identifiable, Equatable {
    let index: Int
    let value: Double

    var id: Int { index }

    static func indexed(_ values: [Double]) -> [ChartPoint] {
        values.enumerated().map { ChartPoint(index: $0.offset, value: $0.element) }
    }

    /// Wertebereich mit etwas Luft oben und unten, damit Linien nicht am Rand kleben.
    static func paddedDomain(_ points: [ChartPoint], paddingFraction: Double = 0.15) -> ClosedRange<Double> {
        let values = points.map(\.value)
        guard let minimum = values.min(), let maximum = values.max() else { return 0...1 }
        let span = maximum - minimum
        let padding = span > 0 ? span * paddingFraction : max(abs(maximum) * 0.05, 1)
        return (minimum - padding)...(maximum + padding)
    }
}
