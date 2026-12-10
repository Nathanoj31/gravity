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
    var usesWeekdays: Bool {
        self != .maxTest
    }

    /// Ob die Mitteilung einen Knopf zum Starten hat (Halte-Timer, Einheit, Max-Test).
    var isStartable: Bool {
        self == .handstand || self == .saturdaySession || self == .maxTest
    }
}
