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
    /// Abstand zwischen Kacheln im 2-spaltigen Raster und zwischen einzelnen Karten (`GravityCard`).
    public static let tileGap: CGFloat = 12

    /// Zusätzlicher Puffer unter dem letzten Inhalt eines scrollenden Screens, über dem Safe Area
    /// der Tab-Leiste. Damit lässt sich auch die letzte Zeile ganz über die schwebenden Knöpfe schieben.
    public static let scrollEndPadding: CGFloat = 24
    /// Höhe des weichen Übergangs über der Tab-Leiste bzw. über schwebenden Knöpfen (`floatingControlsInset()`).
    public static let bottomFadeHeight: CGFloat = 32
}

/// Eckenradien: groß bei Kacheln, Pill-Form bei Buttons und Leisten (design.md, Abschnitt 4).
public enum GravityRadius {
    public static let tile: CGFloat = 22
    public static let quickAccess: CGFloat = 18
    public static let icon: CGFloat = 10
}
