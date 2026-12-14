import DesignSystem
import Domain
import SwiftUI

/// Stufen-Eingabe im Eingabe-Blatt (WO-04, Variante 8B).
///
/// Gewicht: waagrechte Reihe mit den Stufen des Geräts rund um den aktuellen Wert.
/// Wdh.: Raster 1–20. Ein Tipp trägt ein; das Blatt springt danach zum nächsten Feld.
struct SetStepPicker: View {
    let field: SetField
    /// Einheit des Gewichts („kg“ bzw. „lbs“).
    let unit: String
    /// Eingetragener Wert, sonst der Platzhalter.
    let selected: Double?
    /// `selected` ist nur der Platzhalter: weiß umrandet statt gefüllt.
    let isPlaceholder: Bool
    let weights: AvailableWeights
    let onChoose: @MainActor (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            Text(field == .load ? "Gewicht (\(unit)), nur Stufen am Gerät" : "Wiederholungen")
                .font(.gravity(.caption, weight: .semibold))
                .foregroundStyle(GravityColor.textTertiary)
            switch field {
            case .load: weightStages
            case .reps: repGrid
            }
        }
    }

    private var weightStages: some View {
        let stages = Self.stages(around: selected, weights: weights)
        return ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: GravitySpacing.xxSmall) {
                    ForEach(stages, id: \.self) { weight in
                        option(GravityFormat.number(weight), isSelected: weight == selected, width: 64) {
                            onChoose(weight)
                        }
                        .id(weight)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onAppear {
                if let selected { proxy.scrollTo(selected, anchor: .center) }
            }
        }
    }

    private var repGrid: some View {
        let current = selected.map { Int($0.rounded()) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: GravitySpacing.xxSmall), count: 5)
        return LazyVGrid(columns: columns, spacing: GravitySpacing.xxSmall) {
            ForEach(1...20, id: \.self) { reps in
                option("\(reps)", isSelected: reps == current) {
                    onChoose(Double(reps))
                }
            }
        }
    }

    /// Eine Stufe als Kapsel. Der übernommene Wert ist weiß gefüllt, ein nur vorgeschlagener weiß umrandet.
    private func option(
        _ title: String,
        isSelected: Bool,
        width: CGFloat? = nil,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let isFilled = isSelected && !isPlaceholder
        return Button(action: action) {
            Text(title)
                .font(.gravity(.title3, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(isFilled ? GravityColor.background : GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: width)
                .frame(maxWidth: width == nil ? .infinity : nil, minHeight: 46)
                .selectableOutlineBackground(isFilled, in: .capsule)
                .overlay {
                    Capsule().strokeBorder(isSelected && isPlaceholder ? GravityColor.textPrimary : .clear, lineWidth: 2)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }

    /// Bis zu acht Stufen unter und über dem Wert, so wie es sie am Gerät gibt.
    static func stages(around value: Double?, weights: AvailableWeights) -> [Double] {
        let center = value ?? weights.stepped(from: nil, by: 1)
        var result = [center]
        var lower = center
        var upper = center
        for _ in 0..<8 {
            let below = weights.stepped(from: lower, by: -1)
            if below < lower, below >= 0 {
                result.insert(below, at: 0)
                lower = below
            }
            let above = weights.stepped(from: upper, by: 1)
            if above > upper {
                result.append(above)
                upper = above
            }
        }
        return result
    }
}

/// Untere Knopfzeile des Eingabe-Blatts (Variante 2A, 14.12.2026): „Eintragen“ schließt und lässt den Satz
/// offen, damit man Gewicht und Wdh. schon vor dem Satz festlegen kann. „Abhaken“ trägt ein und hakt ab.
/// Zum Ziffernblock wechselt der Umschalter oben rechts im Blatt.
struct SetStepActions: View {
    let onSave: @MainActor () -> Void
    let onComplete: @MainActor () -> Void

    var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            SetSaveButton(action: onSave)
            SetCompleteButton(action: onComplete)
        }
    }
}

/// „Eintragen“: weiße Kontur, Satz bleibt offen.
struct SetSaveButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Text("Eintragen")
                .font(.gravity(.headline))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .outlineBackground(.capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Speichert die Werte, ohne den Satz abzuhaken"))
    }
}

/// „Abhaken“: grün gefüllt wie erledigte Sätze.
struct SetCompleteButton: View {
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Label("Abhaken", systemImage: "checkmark")
                .font(.gravity(.headline))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(GravityColor.Status.success, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
