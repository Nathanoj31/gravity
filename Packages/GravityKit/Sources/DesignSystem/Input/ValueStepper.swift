import SwiftUI

/// Schnelle Eingabe eines Werts (WO-04): − und + in Gerätschritten, Tipp auf die Zahl öffnet
/// Scroll-Rad und Zahlentastatur. Ein leerer Wert zeigt den Platzhalter (z. B. letztes Mal) grau an.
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
        .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
        .sheet(isPresented: $isEditing) {
            ValueEntrySheet(kind: kind, value: value ?? placeholder, onCommit: onChange)
                .presentationDetents([.height(360)])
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

/// Scroll-Rad plus Zahlentastatur als Fallback (WO-04).
struct ValueEntrySheet: View {
    let kind: MetricKind
    let value: Double?
    /// Feste Stufen des Geräts für das Scroll-Rad; `nil` = alle Schritte der Größe.
    var customWheelValues: [Double]?
    let onCommit: @MainActor (Double?) -> Void

    init(kind: MetricKind, value: Double?, wheelValues: [Double]? = nil, onCommit: @escaping @MainActor (Double?) -> Void) {
        self.kind = kind
        self.value = value
        self.customWheelValues = wheelValues.flatMap { $0.isEmpty ? nil : $0 }
        self.onCommit = onCommit
    }

    @Environment(\.dismiss) private var dismiss
    @State private var wheelIndex = 0
    @State private var text = ""
    @FocusState private var isTextFocused: Bool

    private var wheelValues: [Double] {
        customWheelValues ?? kind.wheelValues
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.small) {
                Picker(kind.title, selection: $wheelIndex) {
                    ForEach(wheelValues.indices, id: \.self) { index in
                        Text("\(kind.format(wheelValues[index])) \(kind.unit)").tag(index)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 150)

                TextField(kind == .seconds ? "mm:ss oder Minuten" : "Wert eintippen", text: $text)
                    .keyboardType(kind == .seconds ? .numbersAndPunctuation : .decimalPad)
                    .focused($isTextFocused)
                    .multilineTextAlignment(.center)
                    .padding(GravitySpacing.xSmall)
                    .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: GravityRadius.icon))
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .onAppear(perform: selectInitialValue)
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
                onCommit(kind.parse(text) ?? wheelValues[wheelIndex])
                dismiss()
            }
        }
    }

    private func selectInitialValue() {
        guard let value else { return }
        let closest = wheelValues.indices.min { abs(wheelValues[$0] - value) < abs(wheelValues[$1] - value) }
        wheelIndex = closest ?? 0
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
