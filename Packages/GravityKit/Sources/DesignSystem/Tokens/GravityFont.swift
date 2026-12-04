import SwiftUI

/// Typografie auf Basis von SF Pro. Alle Stile skalieren mit Dynamic Type (NF-10).
public enum GravityFont {
    /// Abschnittsüberschrift im Dashboard, z. B. „Kraft“.
    public static var sectionTitle: Font { .title3.bold() }
    /// Titel oben in einer Kachel.
    public static var tileTitle: Font { .subheadline.weight(.semibold) }
    /// Großer Wert in einer Kachel, z. B. `12.450 kg`.
    public static var tileValue: Font { .system(.title, design: .rounded).weight(.bold) }
    /// Untertitel oder Bewertung unter dem Wert.
    public static var tileSubtitle: Font { .footnote.weight(.medium) }
    /// Titel einer Schnellzugriffs-Kachel.
    public static var quickAccessTitle: Font { .subheadline.weight(.semibold) }

    /// Großer Wert im Kopf einer Detailansicht, z. B. `33 bpm`.
    public static var heroValue: Font { .system(size: 44, weight: .bold, design: .rounded) }
    /// Einheit neben dem großen Wert.
    public static var heroUnit: Font { .system(.title2, design: .rounded).weight(.semibold) }
    /// Wert in einer Kennzahl-Karte oder Statistik-Zelle.
    public static var metricValue: Font { .system(.title2, design: .rounded).weight(.bold) }
    /// Kleine Beschriftung über einer Kennzahl.
    public static var metricLabel: Font { .subheadline.weight(.medium) }
}
