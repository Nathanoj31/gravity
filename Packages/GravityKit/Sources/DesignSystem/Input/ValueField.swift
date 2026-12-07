import SwiftUI

/// Ruhiges Eingabefeld für einen Satzwert, z. B. „80 kg“ oder „8 Wdh.“ (WO-04).
///
/// Zeigt Wert und Einheit groß in einer Kapsel. Ein Tipp öffnet Scroll-Rad und Zahlentastatur.
/// Ein leerer Wert zeigt den Platzhalter (z. B. letztes Mal) grau an und wird beim Abhaken übernommen.
/// Abgehakte Sätze färben Fläche und Wert grün (`GravityColor.Status.success`), wie bei Bevel.
public struct ValueField: View {
    private let kind: MetricKind
    private let value: Double?
    private let placeholder: Double?
    private let prefix: String?
    private let isCompleted: Bool
    private let onChange: @MainActor (Double?) -> Void
    @State private var isEditing = false

    /// - Parameters:
    ///   - prefix: Kurzes Zeichen vor dem Wert, z. B. „+“ für Zusatzgewicht.
    ///   - isCompleted: Abgehakter Satz: grüne Fläche und grüner Wert.
    public init(
        _ kind: MetricKind,
        value: Double?,
        placeholder: Double? = nil,
        prefix: String? = nil,
        isCompleted: Bool = false,
        onChange: @escaping @MainActor (Double?) -> Void
    ) {
        self.kind = kind
        self.value = value
        self.placeholder = placeholder
        self.prefix = prefix
        self.isCompleted = isCompleted
        self.onChange = onChange
    }

    public var body: some View {
        Button {
            isEditing = true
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
                        .foregroundStyle(isCompleted ? GravityColor.Status.success.opacity(0.7) : GravityColor.textTertiary)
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
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.snappy, value: value)
        .animation(.snappy, value: isCompleted)
        .accessibilityLabel(kind.title)
        .accessibilityValue(valueText)
        .accessibilityHint(Text("Öffnet die Eingabe"))
        .sheet(isPresented: $isEditing) {
            ValueEntrySheet(kind: kind, value: value ?? placeholder, onCommit: onChange)
                .presentationDetents([.height(360)])
                .gravityTheme()
        }
    }

    private var valueColor: Color {
        if isCompleted { return GravityColor.Status.success }
        return value == nil ? GravityColor.textTertiary : GravityColor.textPrimary
    }

    private var valueText: String {
        guard let shown = value ?? placeholder else { return "–" }
        return kind.format(shown)
    }
}

#Preview {
    HStack {
        ValueField(.weight(step: 2.5), value: 82.5) { _ in }
        ValueField(.reps, value: nil, placeholder: 8) { _ in }
        ValueField(.reps, value: 8, isCompleted: true) { _ in }
    }
    .padding()
    .background(GravityColor.surface)
    .gravityTheme()
}
