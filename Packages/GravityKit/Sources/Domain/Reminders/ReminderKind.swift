import Foundation

/// Lokale Erinnerungen von Gravity (Einstellungen → Erinnerungen).
///
/// Die Rohwerte stehen in UserDefaults und in den Kennungen geplanter Mitteilungen: nie ändern.
public enum ReminderKind: String, CaseIterable, Codable, Sendable {
    case handstand
    case gtg
    case creatine
    case phoneAway
    case maxTest
    case saturdaySession
    case protein
    /// Das Gym schließt an einem Trainingstag früher als sonst (Feiertage, Ideenliste 15.12.2026).
    case gymHours
}

/// Meldet, dass etwas eingetragen wurde, das eine Erinnerung erledigt (Zuhause-Einheit, GtG-Satz, Creatin …).
/// Die Erinnerung entfällt dann für heute; bei GtG nur der nächste Termin, bis das Tagesziel erreicht ist.
@MainActor
public protocol ReminderActivityLogging: AnyObject {
    func activityLogged(_ kind: ReminderKind, at date: Date)
}

public extension ReminderKind {
    var title: String {
        switch self {
        case .handstand: String(localized: "Handstand")
        case .gtg: String(localized: "Grease the Groove")
        case .creatine: String(localized: "Creatin")
        case .phoneAway: String(localized: "Handy weg")
        case .maxTest: String(localized: "Max-Test")
        case .saturdaySession: String(localized: "Samstagseinheit")
        case .protein: String(localized: "Protein")
        case .gymHours: String(localized: "Gym schließt früher")
        }
    }

    /// SF Symbol für Einstellungen, Home und die Tagesleiste.
    var symbolName: String {
        switch self {
        case .handstand: "figure.gymnastics"
        case .gtg: "arrow.triangle.2.circlepath"
        case .creatine: "pills.fill"
        case .phoneAway: "moon.zzz.fill"
        case .maxTest: "flag.checkered"
        case .saturdaySession: "figure.core.training"
        case .protein: "fork.knife"
        case .gymHours: "clock.badge.exclamationmark"
        }
    }

    /// Wird von Hand abgehakt (Home, Mitteilung) statt durch einen Eintrag erledigt.
    var isCheckable: Bool {
        self == .creatine || self == .phoneAway
    }

    /// Nur GtG kennt mehrere Uhrzeiten am Tag.
    var allowsMultipleTimes: Bool {
        self == .gtg
    }

    /// Der Max-Test richtet sich nach dem letzten Test (alle n Wochen), nicht nach Wochentagen.
    /// Max-Test und Gym-Zeiten richten sich nach anderen Daten (letzter Test, Trainingstage), nicht nach Wochentagen.
    var usesWeekdays: Bool {
        self != .maxTest && self != .gymHours
    }

    /// Ob die Mitteilung einen Knopf zum Starten hat (Halte-Timer, Einheit, Max-Test).
    var isStartable: Bool {
        self == .handstand || self == .saturdaySession || self == .maxTest
    }

    /// Kann statt zu einer festen Uhrzeit X Minuten nach dem Aufwachen kommen (Ideenliste 15.12., Variante 6A).
    /// Nur Erinnerungen mit einer Uhrzeit, die sinnvoll am Morgen liegen können.
    var supportsWakeAnchor: Bool {
        switch self {
        case .creatine, .handstand, .saturdaySession, .maxTest: true
        case .gtg, .phoneAway, .protein, .gymHours: false
        }
    }

    /// Hat einen Knopf „In 30 Min erinnern“. Bei Protein und Gym-Zeiten ergibt das keinen Sinn.
    var isSnoozable: Bool {
        self != .protein && self != .gymHours
    }
}
