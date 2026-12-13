import Domain
import SwiftUI

/// Ruhiges Eingabefeld für einen Satzwert, z. B. „80 kg“ oder „8 Wdh.“ (WO-04).
///
/// Zeigt Wert und Einheit groß in einer Kapsel. Ein Tipp öffnet Scroll-Rad und Zahlentastatur
/// (oder, mit `onTap`, eine eigene Eingabe wie den Satz-Ziffernblock).
/// Gewichte im Scroll-Rad sind nur Stufen, die es am Gerät gibt (`weights`).
/// Ein leerer Wert zeigt den Platzhalter (z. B. letztes Mal) grau an und wird beim Abhaken übernommen.
/// Feld mit Kontur ohne Fläche (Runde 4, 10B); abgehakte Sätze färben Kontur und Wert grün (`GravityColor.Status.success`).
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
    private let onTap: (@MainActor () -> Void)?
    @State private var isEditing = false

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
                        .font(.gravity(.subheadline, weight: .bold))
                        .foregroundStyle(GravityColor.textSecondary)
                }
                Text(valueText)
                    .font(.gravity(.title3, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .contentTransition(.numericText())
                if !kind.unit.isEmpty {
                    Text(kind.unit)
                        .font(.gravity(.subheadline, weight: .medium))
                        .foregroundStyle(unitColor)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, GravitySpacing.xSmall)
            // Kontur statt Fläche (Design-Runde 4, 10B): erledigt grün, aktueller Satz weiß, sonst fein.
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1.5)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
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

    private var borderColor: Color {
        if isCompleted { return GravityColor.Status.success.opacity(0.8) }
        if isCurrent { return GravityColor.textPrimary.opacity(0.7) }
        return GravityColor.textPrimary.opacity(0.16)
    }

    private var valueColor: Color {
        if isCompleted { return GravityColor.Status.success }
        if value != nil { return GravityColor.textPrimary }
        return isCurrent ? GravityColor.textSecondary : GravityColor.textTertiary
    }

    private var unitColor: Color {
        if isCompleted { return GravityColor.Status.success.opacity(0.7) }
        return isCurrent ? GravityColor.textSecondary : GravityColor.textTertiary
    }

    private var valueText: String {
        guard let shown = value ?? placeholder else { return "–" }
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
