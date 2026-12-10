import Domain
import SwiftUI

public extension GoalActivity {
    /// Gym in der Kraft-Farbe, alles Zuhause (Handstand, Samstag, GtG) in Violett.
    var color: Color {
        isGym ? GravityColor.Data.strength : GravityColor.Data.home
    }

    var systemImage: String {
        switch self {
        case .gym: "dumbbell.fill"
        case .gtg: "repeat"
        case .routine(HomeRoutine.handstand.id): "figure.gymnastics"
        case .routine(HomeRoutine.saturday.id): "figure.strengthtraining.functional"
        case .routine: "house.fill"
        }
    }
}
