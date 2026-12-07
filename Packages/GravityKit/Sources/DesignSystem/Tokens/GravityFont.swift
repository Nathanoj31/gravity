import SwiftUI

/// Typografie auf Basis von SF Pro. Alle Stile skalieren mit Dynamic Type (NF-10).
public enum GravityFont {
    /// Abschnittsüberschrift im Dashboard, z. B. „Kraft“.
    public static var sectionTitle: Font { .title3.bold() }
    /// Titel oben in einer Kachel, weiß wie bei Bevel.
    public static var tileTitle: Font { .callout.weight(.semibold) }
    /// Großer Wert in einer Kachel, z. B. `12.450 kg`. Schlichtes SF Pro statt Rounded, wie bei Bevel.
    public static var tileValue: Font { .title2.weight(.semibold) }
    /// Beschriftung oder Bewertung unter dem Wert („Aktive Dauer“, „Gut“).
    public static var tileSubtitle: Font { .callout.weight(.medium) }
    /// Titel einer Schnellzugriffs-Kachel.
    public static var quickAccessTitle: Font { .subheadline.weight(.semibold) }

    /// Großer Wert im Kopf einer Detailansicht, z. B. `33 bpm`.
    public static var heroValue: Font { .system(size: 44, weight: .semibold) }
    /// Einheit neben dem großen Wert.
    public static var heroUnit: Font { .title2.weight(.semibold) }
    /// Wert in einer Kennzahl-Karte oder Statistik-Zelle.
    public static var metricValue: Font { .title2.weight(.semibold) }
    /// Kleine Beschriftung über einer Kennzahl.
    public static var metricLabel: Font { .subheadline.weight(.medium) }
}
