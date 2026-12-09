import Foundation

/// Passendes SF-Symbol für einen Gegenstand der Gym-Tasche, erkannt am Namen (z. B. „Kopfhörer“ → Kopfhörer).
/// Unbekannte Namen bekommen die Tasche.
public enum GymBagSymbol {
    private static let keywords: [(words: [String], symbol: String)] = [
        (["kopfhörer", "airpods", "earbuds"], "headphones"),
        (["handtuch", "towel"], "hands.and.sparkles.fill"),
        (["flasche", "wasser", "trink", "shaker"], "waterbottle.fill"),
        (["schloss", "spind", "lock"], "lock.fill"),
        (["gürtel", "guertel", "belt"], "figure.strengthtraining.traditional"),
        (["kreide", "magnesia", "chalk"], "hand.raised.fingers.spread.fill"),
        (["zughilfe", "strap", "handschuh", "glove"], "hand.raised.fill"),
        (["karte", "ausweis", "mitglied", "card"], "creditcard.fill"),
        (["schuh", "shoe"], "shoe.fill"),
        (["ladekabel", "kabel", "powerbank", "akku"], "battery.100percent.bolt"),
        (["protein", "snack", "riegel", "banane"], "takeoutbag.and.cup.and.straw.fill"),
        (["shirt", "kleidung", "hose", "socken"], "tshirt.fill"),
        (["duschgel", "shampoo", "dusch"], "shower.fill"),
        (["knie", "bandage", "sleeve"], "bandage.fill"),
        (["band", "resistance"], "circle.dashed"),
        (["schlüssel", "key"], "key.fill"),
    ]

    public static func systemImage(for name: String) -> String {
        let lowered = name.lowercased()
        return keywords.first { entry in entry.words.contains { lowered.contains($0) } }?.symbol ?? "bag.fill"
    }
}
