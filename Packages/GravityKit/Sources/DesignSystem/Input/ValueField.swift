import Domain
import SwiftUI

/// Ruhiges Eingabefeld für einen Satzwert, z. B. „80 kg“ oder „8 Wdh.“ (WO-04).
///
/// Zeigt Wert und Einheit groß in einer Kapsel. Ein Tipp öffnet Scroll-Rad und Zahlentastatur
/// (oder, mit `onTap`, eine eigene Eingabe wie den Satz-Ziffernblock).
/// Mit `isDraggable` ändert Wischen nach rechts bzw. links den Wert Stufe für Stufe, mit Haptik je Stufe.
/// Waagrecht, weil senkrechtes Wischen die Liste scrollt. Gewichte springen dabei nur auf Stufen,
/// die es am Gerät gibt (`weights`).
/// Ein leerer Wert zeigt den Platzhalter (z. B. letztes Mal) grau an und wird beim Abhaken übernommen.
/// Abgehakte Sätze färben Fläche und Wert grün (`GravityColor.Status.success`), wie bei Bevel.
/// Der aktuelle Satz bekommt analog dazu eine weiße Kontur und hellere Werte (`isCurrent`).
public struct ValueField: View {
    private let kind: MetricKind
    private let value: Double?
    private let placeholder: Double?
    private let prefix: String?
    private let isCompleted: Bool
    private let isCurrent: Bool
    private let onChange: @MainActor (Double?) -> Void
    private let weights: AvailableWeights?
    private let isDraggable: Bool
    private let onTap: (@MainActor () -> Void)?
    @State private var isEditing = false
    /// Wert während des Wischens; gespeichert wird erst beim Loslassen.
    @State private var dragValue: Double?
    /// `true`, sobald die Geste waagrecht ist; `false` = senkrecht, die Liste scrollt.
    @State private var dragIsHorizontal: Bool?

    /// Wischstrecke pro Stufe in Punkten.
    static let pointsPerStep: CGFloat = 22

    /// - Parameters:
    ///   - prefix: Kurzes Zeichen vor dem Wert, z. B. „+“ für Zusatzgewicht.
    ///   - isCompleted: Abgehakter Satz: grüne Fläche und grüner Wert.
    ///   - isCurrent: Satz, an dem das Training gerade steht: weiße Kontur, Platzhalter heller.
    public init(
        _ kind: MetricKind,
        value: Double?,
        placeholder: Double? = nil,
        prefix: String? = nil,
        isCompleted: Bool = false,
        isCurrent: Bool = false,
        weights: AvailableWeights? = nil,
        isDraggable: Bool = false,
        onTap: (@MainActor () -> Void)? = nil,
        onChange: @escaping @MainActor (Double?) -> Void
    ) {
        self.kind = kind
        self.value = value
        self.placeholder = placeholder
        self.prefix = prefix
        self.isCompleted = isCompleted
        self.isCurrent = isCurrent && !isCompleted
        self.weights = weights
        self.isDraggable = isDraggable
        self.onTap = onTap
        self.onChange = onChange
    }

    public var body: some View {
        Button {
            if let onTap {
                onTap()
            } else {
                isEditing = true
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let prefix {
                    Text(prefix)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Text(valueText)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .contentTransition(.numericText())
                if !kind.unit.isEmpty {
                    Text(kind.unit)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(unitColor)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, GravitySpacing.xSmall)
            .background(
                isCompleted ? GravityColor.Status.success.opacity(0.16) : GravityColor.surfaceElevated,
                in: .rect(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                if isCurrent {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(GravityColor.textPrimary.opacity(0.55), lineWidth: 1.5)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(dragGesture, including: isDraggable ? .all : .subviews)
        .sensoryFeedback(.selection, trigger: dragValue) { _, new in new != nil }
        .scaleEffect(dragValue == nil ? 1 : 1.04)
        .animation(.snappy, value: value)
        .animation(.snappy, value: isCompleted)
        .animation(.snappy, value: isCurrent)
        .accessibilityLabel(kind.title)
        .accessibilityValue(valueText)
        .accessibilityHint(Text("Öffnet die Eingabe"))
        .sheet(isPresented: $isEditing) {
            ValueEntrySheet(kind: kind, value: value ?? placeholder, wheelValues: weights?.weights, onCommit: onChange)
                .presentationDetents([.height(360)])
                .gravityTheme()
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { gesture in
                if dragIsHorizontal == nil {
                    dragIsHorizontal = abs(gesture.translation.width) > abs(gesture.translation.height)
                }
                guard dragIsHorizontal == true else { return }
                let steps = Int((gesture.translation.width / Self.pointsPerStep).rounded(.towardZero))
                let stepped = steppedValue(from: value ?? placeholder, by: steps)
                if stepped != dragValue {
                    dragValue = stepped
                }
            }
            .onEnded { _ in
                if dragIsHorizontal == true, let dragValue, dragValue != value {
                    onChange(dragValue)
                }
                dragValue = nil
                dragIsHorizontal = nil
            }
    }

    /// Geht `steps` Stufen weiter: bei Gewichten nur über echte Stufen des Geräts, sonst im Schritt der Größe.
    private func steppedValue(from start: Double?, by steps: Int) -> Double {
        if case .weight = kind, let weights {
            return weights.stepped(from: start, by: steps)
        }
        var current = start
        for _ in 0..<abs(steps) {
            current = kind.stepped(current, increase: steps > 0)
        }
        return current ?? 0
    }

    private var valueColor: Color {
        if dragValue != nil { return GravityColor.textPrimary }
        if isCompleted { return GravityColor.Status.success }
        if value != nil { return GravityColor.textPrimary }
        return isCurrent ? GravityColor.textSecondary : GravityColor.textTertiary
    }

    private var unitColor: Color {
        if isCompleted { return GravityColor.Status.success.opacity(0.7) }
        return isCurrent ? GravityColor.textSecondary : GravityColor.textTertiary
    }

    private var valueText: String {
        guard let shown = dragValue ?? value ?? placeholder else { return "–" }
        return kind.format(shown)
    }
}

#Preview {
    HStack {
        ValueField(.weight(step: 2.5), value: 82.5) { _ in }
        ValueField(.reps, value: nil, placeholder: 8, isCurrent: true) { _ in }
        ValueField(.reps, value: 8, isCompleted: true) { _ in }
    }
    .padding()
    .background(GravityColor.surface)
    .gravityTheme()
}
