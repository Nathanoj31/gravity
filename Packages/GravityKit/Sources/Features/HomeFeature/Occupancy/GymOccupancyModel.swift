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
    /// Öffnungszeiten von der Clubseite; `nil`, solange nichts geladen ist oder das Lesen nicht klappt.
    public private(set) var openingHours: GymOpeningHours?
    private let provider: any GymOccupancyProviding
    private let hoursProvider: (any GymOpeningHoursProviding)?

    public init(provider: any GymOccupancyProviding, openingHours: (any GymOpeningHoursProviding)? = nil) {
        self.provider = provider
        self.hoursProvider = openingHours
    }

    public var week: GymWeekOccupancy? {
        if case .loaded(let week) = state { return week }
        return nil
    }

    public func load(forceRefresh: Bool = false) async {
        if let hoursProvider {
            if openingHours == nil { openingHours = await hoursProvider.cachedOpeningHours() }
            // Die Zeiten laden nebenher; ohne sie fehlt nur die Zeile „Offen bis …“. Auch beim Herunterziehen
            // gilt ihr Zwischenspeicher (12 Stunden): Die Clubseite ändert sich selten und ist eine ganze Webseite.
            Task { openingHours = await hoursProvider.openingHours(forceRefresh: false) ?? openingHours }
        }
        if week == nil { state = .loading }
        do {
            state = .loaded(try await provider.weekOccupancy(forceRefresh: forceRefresh))
        } catch {
            let message = (error as? GymOccupancyError)?.errorDescription ?? GymOccupancyError.unavailable.errorDescription ?? ""
            // Ein bereits geladener Stand bleibt sichtbar; nur ohne Daten gilt „nicht verfügbar“.
            if week == nil { state = .unavailable(message) }
        }
    }

    /// Zeile unter der Auslastung: „Offen bis 23:00“, an Sondertagen „Heute nur bis 14:00“, vor der Öffnung
    /// „Heute 9:00 – 14:00“. Nach Schluss nichts, das sagt die Auslastung schon.
    public func openingLine(now: Date = .now, calendar: Calendar = .current) -> (text: String, isSpecial: Bool)? {
        guard let hours = openingHours?.hours(on: now, calendar: calendar) else { return nil }
        let isEarly = openingHours?.closesEarly(on: now, calendar: calendar) != nil
        if hours.isClosed {
            return isEarly ? (String(localized: "Heute geschlossen"), true) : nil
        }
        let minute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        if minute < hours.opens {
            return (String(localized: "Heute \(hours.text)"), isEarly)
        }
        guard minute < hours.closes else { return nil }
        return isEarly
            ? (String(localized: "Heute nur bis \(hours.closingText)"), true)
            : (String(localized: "Offen bis \(hours.closingText)"), false)
    }
}
