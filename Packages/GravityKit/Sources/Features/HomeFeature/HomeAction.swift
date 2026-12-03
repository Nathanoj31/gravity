/// Aktionen aus dem Home-Tab, die andere Bereiche betreffen.
/// Das Feature meldet nur die Absicht; der AppRouter entscheidet, wohin navigiert wird.
public enum HomeAction: Hashable, Sendable {
    case startFreeWorkout
    case logBodyWeight
    case startCardio
    case openPlans
}
