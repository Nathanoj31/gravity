import Domain
import Foundation

// Aufwachen für Erinnerungen „nach dem Aufwachen“ (Variante 6A, 17.12.2026).
extension HealthSyncManager {
    /// Heutiges Aufwachen aus den Schlafdaten (Erinnerung nach dem Aufwachen); `nil` ohne Abgleich oder Daten.
    /// Bei gesperrtem iPhone sind Health-Daten nicht lesbar: Dann ebenfalls `nil`, die Ersatz-Uhrzeit greift.
    public func wakeUpToday() async -> Date? {
        guard isEnabled, store.isAvailable else { return nil }
        let date = now()
        let since = Calendar.current.startOfDay(for: date).addingTimeInterval(-12 * 3_600)
        let intervals = (try? await store.sleepIntervals(since: since)) ?? []
        return SleepNight.wakeUp(from: intervals, now: date)
    }

    /// Meldet neue Schlafdaten, auch im Hintergrund. Einmal beim Start aufrufen.
    public func observeSleep(_ onChange: @escaping @Sendable () async -> Void) {
        guard isEnabled, store.isAvailable else { return }
        store.observeSleep(onChange)
    }
}
