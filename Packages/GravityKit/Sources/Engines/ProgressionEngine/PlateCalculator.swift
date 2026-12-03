/// Verfügbare Scheiben einer Größe (SE-03).
public struct PlateStock: Hashable, Sendable {
    /// Gewicht einer Scheibe in kg.
    public var weight: Double
    /// Anzahl Paare (je eine Scheibe pro Seite).
    public var pairs: Int

    public init(weight: Double, pairs: Int) {
        self.weight = weight
        self.pairs = pairs
    }

    /// Übliches Studio-Sortiment.
    public static let standard: [PlateStock] = [
        PlateStock(weight: 25, pairs: 4),
        PlateStock(weight: 20, pairs: 4),
        PlateStock(weight: 15, pairs: 2),
        PlateStock(weight: 10, pairs: 2),
        PlateStock(weight: 5, pairs: 2),
        PlateStock(weight: 2.5, pairs: 2),
        PlateStock(weight: 1.25, pairs: 2),
    ]
}

/// Beladung einer Stange: Scheiben pro Seite.
public struct PlateLoad: Hashable, Sendable {
    public var barWeight: Double
    /// Scheiben einer Seite, schwerste zuerst.
    public var platesPerSide: [Double]

    public init(barWeight: Double, platesPerSide: [Double]) {
        self.barWeight = barWeight
        self.platesPerSide = platesPerSide.sorted(by: >)
    }

    public var total: Double {
        barWeight + 2 * platesPerSide.reduce(0, +)
    }
}

/// Plattenrechner (WO-05): Scheiben für ein Zielgewicht und Gesamtgewicht aus Scheiben.
public struct PlateCalculator: Sendable {
    public var barWeight: Double
    public var inventory: [PlateStock]

    public init(barWeight: Double = 20, inventory: [PlateStock] = PlateStock.standard) {
        self.barWeight = barWeight
        self.inventory = inventory.filter { $0.weight > 0 && $0.pairs > 0 }.sorted { $0.weight > $1.weight }
    }

    /// Schwerste erreichbare Beladung bis höchstens `target` (gierig von schwer nach leicht).
    /// Liegt das Ziel unter der leeren Stange, kommt die leere Stange zurück.
    public func load(for target: Double) -> PlateLoad {
        var remaining = (target - barWeight) / 2
        var plates: [Double] = []
        for stock in inventory {
            var used = 0
            while used < stock.pairs, stock.weight <= remaining + 1e-9 {
                plates.append(stock.weight)
                remaining -= stock.weight
                used += 1
            }
        }
        return PlateLoad(barWeight: barWeight, platesPerSide: plates)
    }

    /// Nächstes erreichbares Gewicht zum Ziel (auf- oder abgerundet).
    public func nearestWeight(to target: Double) -> Double {
        let below = load(for: target).total
        guard below < target - 1e-9 else { return below }
        let smallest = inventory.last?.weight ?? 0
        let above = load(for: target + 2 * smallest).total
        return abs(above - target) < abs(target - below) ? above : below
    }
}
