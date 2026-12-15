import SwiftUI

/// Schnelle Eingabe eines Werts (WO-04): − und + in Gerätschritten, Tipp auf die Zahl öffnet
/// das Ziffernfeld. Ein leerer Wert zeigt den Platzhalter (z. B. letztes Mal) grau an.
public struct ValueStepper: View {
    private let kind: MetricKind
    private let value: Double?
    private let placeholder: Double?
    private let onChange: @MainActor (Double?) -> Void
    @State private var isEditing = false

    public init(_ kind: MetricKind, value: Double?, placeholder: Double? = nil, onChange: @escaping @MainActor (Double?) -> Void) {
        self.kind = kind
        self.value = value
        self.placeholder = placeholder
        self.onChange = onChange
    }

    public var body: some View {
        HStack(spacing: 0) {
            stepButton(increase: false)
            Button {
                isEditing = true
            } label: {
                Text(displayText)
                    .font(.gravity(.body, weight: .semibold).monospacedDigit())
                    .foregroundStyle(value == nil ? GravityColor.textTertiary : GravityColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(kind.title)
            .accessibilityValue(displayText)
            .accessibilityHint(Text("Öffnet die Eingabe"))
            stepButton(increase: true)
        }
        .outlineBackground(.rect(cornerRadius: GravityRadius.icon, style: .continuous))
        .sheet(isPresented: $isEditing) {
            ValueEntrySheet(kind: kind, value: value ?? placeholder, onCommit: onChange)
                .presentationDetents([.height(520)])
                .gravityTheme()
        }
    }

    private var displayText: String {
        if let shown = value ?? placeholder {
            return kind.format(shown)
        }
        return "–"
    }

    private func stepButton(increase: Bool) -> some View {
        Button {
            onChange(kind.stepped(value ?? placeholder, increase: increase))
        } label: {
            Image(systemName: increase ? "plus" : "minus")
                .font(.gravity(.footnote, weight: .bold))
                .frame(width: 32, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(GravityColor.textSecondary)
        .accessibilityLabel(increase ? Text("\(kind.title) erhöhen") : Text("\(kind.title) verringern"))
    }
}

/// Eingabe eines einzelnen Werts über das eigene Ziffernfeld (14.12.2026, ersetzt das Scroll-Rad).
///
/// Oben groß die Zahl mit Einheit, darunter `DecimalKeypad`. Der bisherige Wert steht grau als Platzhalter;
/// „Fertig“ ohne Eingabe behält ihn. Zeiten tippt man wie bei einer Eieruhr: „1230“ = 12:30.
/// Das Scroll-Rad ist weg: Bei feinen Schritten (Gewichtsschritt 0,25 kg) hatte es 1.600 Zeilen und
/// hängte die App so lange auf, dass iOS sie beendete (Absturz 14.12.2026).
struct ValueEntrySheet: View {
    let kind: MetricKind
    let value: Double?
    let onCommit: @MainActor (Double?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    init(kind: MetricKind, value: Double?, onCommit: @escaping @MainActor (Double?) -> Void) {
        self.kind = kind
        self.value = value
        self.onCommit = onCommit
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.medium) {
                BigValueDisplay(text: shownText, unit: kind == .seconds ? "" : kind.unit, placeholder: placeholderText)
                DecimalKeypad(text: $text, maxIntegerDigits: maxIntegerDigits, maxFractionDigits: maxFractionDigits)
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.small)
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Leeren") {
                onCommit(nil)
                dismiss()
            }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Fertig") {
                if let typed = typedValue {
                    onCommit(typed)
                }
                dismiss()
            }
        }
    }

    // MARK: Eingabe

    /// Bisheriger Wert grau, solange nichts getippt ist.
    private var placeholderText: String {
        guard let value else { return "0" }
        return kind.format(value)
    }

    /// Getippter Text; bei Zeiten als Uhr, z. B. „1230“ → „12:30“.
    private var shownText: String {
        guard kind == .seconds, !text.isEmpty else { return text }
        let digits = text.count <= 2 ? text : String(text.dropLast(2)) + ":" + String(text.suffix(2))
        return digits
    }

    /// Getippter Wert in Speichereinheit, `nil` ohne Eingabe.
    private var typedValue: Double? {
        guard !text.isEmpty else { return nil }
        if kind == .seconds {
            let number = Int(text) ?? 0
            return Double(number / 100 * 60 + number % 100)
        }
        return kind.parse(text)
    }

    private var maxIntegerDigits: Int {
        switch kind {
        case .seconds, .watts: 4
        default: 3
        }
    }

    private var maxFractionDigits: Int {
        switch kind {
        case .weight, .meters: 2
        case .incline, .speed: 1
        case .reps, .level, .watts, .seconds: 0
        }
    }
}

#Preview {
    VStack {
        ValueStepper(.weight(step: 2.5), value: 82.5) { _ in }
        ValueStepper(.reps, value: nil, placeholder: 8) { _ in }
        ValueStepper(.seconds, value: 750) { _ in }
    }
    .padding()
    .background(GravityColor.surface)
    .gravityTheme()
}
