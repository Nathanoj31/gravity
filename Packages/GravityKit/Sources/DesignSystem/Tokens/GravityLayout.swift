import CoreGraphics

/// Abstände im 4-pt-Raster.
public enum GravitySpacing {
    public static let xxSmall: CGFloat = 4
    public static let xSmall: CGFloat = 8
    public static let small: CGFloat = 12
    public static let medium: CGFloat = 16
    public static let large: CGFloat = 24
    public static let xLarge: CGFloat = 32

    /// Seitlicher Rand von Bildschirminhalten.
    public static let screenHorizontal: CGFloat = 16
    /// Abstand zwischen Kacheln im 2-spaltigen Raster.
    public static let tileGap: CGFloat = 12
}

/// Eckenradien: groß bei Kacheln, Pill-Form bei Buttons und Leisten (design.md, Abschnitt 4).
public enum GravityRadius {
    public static let tile: CGFloat = 22
    public static let quickAccess: CGFloat = 18
    public static let icon: CGFloat = 10
}
