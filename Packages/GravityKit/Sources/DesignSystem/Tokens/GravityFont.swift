import SwiftUI

/// Typografie in der gewählten Schrift (`FontChoice`: SF Pro, Space Grotesk oder Sora). Alle Stile skalieren mit Dynamic Type (NF-10).
public enum GravityFont {
    /// Abschnittsüberschrift, z. B. „KRAFT“: kleine Versalien mit Sperrung (`SectionTitle`).
    public static var sectionTitle: Font { .gravity(.footnote, weight: .bold) }
    /// Titel oben in einer Kachel, weiß wie bei Bevel.
    public static var tileTitle: Font { .gravity(.callout, weight: .semibold) }
    /// Großer Wert in einer Kachel, z. B. `12.450 kg`. Schlichtes SF Pro statt Rounded, wie bei Bevel.
    public static var tileValue: Font { .gravity(.title2, weight: .semibold) }
    /// Beschriftung oder Bewertung unter dem Wert („Aktive Dauer“, „Gut“).
    public static var tileSubtitle: Font { .gravity(.callout, weight: .medium) }
    /// Titel einer Schnellzugriffs-Kachel.
    public static var quickAccessTitle: Font { .gravity(.subheadline, weight: .semibold) }

    /// Großer Wert im Kopf einer Detailansicht, z. B. `33 bpm`.
    public static var heroValue: Font { .gravity(size: 44, weight: .semibold) }
    /// Einheit neben dem großen Wert.
    public static var heroUnit: Font { .gravity(.title2, weight: .semibold) }
    /// Wert in einer Kennzahl-Karte oder Statistik-Zelle.
    public static var metricValue: Font { .gravity(.title2, weight: .semibold) }
    /// Kleine Beschriftung über einer Kennzahl.
    public static var metricLabel: Font { .gravity(.subheadline, weight: .medium) }
}
