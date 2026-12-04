import Foundation

public extension WorkoutDigest {
    /// Das passende frühere Training zum Vergleichen: derselbe Plan-Tag, sonst einfach das letzte davor.
    /// - Parameter digests: Alle Trainings, in beliebiger Reihenfolge.
    func previousComparable(in digests: [WorkoutDigest]) -> WorkoutDigest? {
        let earlier = digests
            .filter { $0.startedAt < startedAt && $0.id != id }
            .sorted { $0.startedAt > $1.startedAt }
        if let planDayID, let samePlanDay = earlier.first(where: { $0.planDayID == planDayID }) {
            return samePlanDay
        }
        return earlier.first
    }
}
