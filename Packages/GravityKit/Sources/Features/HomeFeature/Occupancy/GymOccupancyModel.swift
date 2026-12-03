import Foundation
import GymOccupancyService
import Observation

/// Lädt die Gym-Auslastung für Kachel und Detailseite (SY-05).
/// Fehler betreffen nur diesen Bereich: Er zeigt dann „nicht verfügbar“.
@MainActor
@Observable
public final class GymOccupancyModel {
    public enum State: Equatable {
        case idle
        case loading
        case loaded(GymWeekOccupancy)
        case unavailable(String)
    }

    public private(set) var state: State = .idle
    private let provider: any GymOccupancyProviding

    public init(provider: any GymOccupancyProviding) {
        self.provider = provider
    }

    public var week: GymWeekOccupancy? {
        if case .loaded(let week) = state { return week }
        return nil
    }

    public func load(forceRefresh: Bool = false) async {
        if week == nil { state = .loading }
        do {
            state = .loaded(try await provider.weekOccupancy(forceRefresh: forceRefresh))
        } catch {
            let message = (error as? GymOccupancyError)?.errorDescription ?? GymOccupancyError.unavailable.errorDescription ?? ""
            // Ein bereits geladener Stand bleibt sichtbar; nur ohne Daten gilt „nicht verfügbar“.
            if week == nil { state = .unavailable(message) }
        }
    }
}

extension OccupancySlot {
    /// Einordnung in Worten, unabhängig von der Schreibweise der Website.
    var levelText: String {
        switch percentage {
        case ..<25: "Wenig los"
        case ..<50: "Normal"
        case ..<75: "Gut besucht"
        default: "Voll"
        }
    }
}
