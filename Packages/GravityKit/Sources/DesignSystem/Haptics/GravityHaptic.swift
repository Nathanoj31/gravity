import SwiftUI

/// Haptisches Feedback für die Momente aus WO-19. Zentral definiert, damit sich
/// alle Stellen der App gleich anfühlen.
public enum GravityHaptic: Sendable, CaseIterable {
    case setCompleted
    case restFinished
    case personalRecord
    case workoutFinished
    case selection

    /// Schalter in den Einstellungen; ohne Eintrag ist Haptik an.
    public static let isEnabledKey = "settings.haptics"

    public static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: isEnabledKey) as? Bool ?? true
    }

    public var feedback: SensoryFeedback {
        switch self {
        case .setCompleted: .impact(weight: .medium)
        case .restFinished: .warning
        case .personalRecord: .success
        case .workoutFinished: .success
        case .selection: .selection
        }
    }
}

public extension View {
    /// Löst `haptic` aus, sobald sich `trigger` ändert, sofern Haptik in den Einstellungen an ist.
    func gravityHaptic(_ haptic: GravityHaptic, trigger: some Equatable) -> some View {
        sensoryFeedback(haptic.feedback, trigger: trigger) { _, _ in GravityHaptic.isEnabled }
    }
}
