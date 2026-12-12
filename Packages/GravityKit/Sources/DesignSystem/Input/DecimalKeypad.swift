import SwiftUI

/// Ziffernfeld für Kommazahlen (z. B. Körpergewicht 78,4): 1–9, darunter Komma, 0, Löschen.
///
/// Arbeitet auf dem eingegebenen Text, damit „78,“ während der Eingabe stehen bleibt.
/// `DecimalKeypad.value(of:)` macht daraus eine Zahl.
public struct DecimalKeypad: View {
    @Binding private var text: String
    private let maxIntegerDigits: Int
    private let maxFractionDigits: Int

    public init(text: Binding<String>, maxIntegerDigits: Int = 3, maxFractionDigits: Int = 1) {
        _text = text
        self.maxIntegerDigits = maxIntegerDigits
        self.maxFractionDigits = maxFractionDigits
    }

    private enum Key: Hashable {
        case digit(Int)
        case comma
        case delete
    }

    private let rows: [[Key]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.comma, .digit(0), .delete],
    ]

    public var body: some View {
        VStack(spacing: GravitySpacing.small) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: GravitySpacing.small) {
                    ForEach(row, id: \.self) { key in
                        button(for: key)
                    }
                }
            }
        }
        .gravityHaptic(.selection, trigger: text)
    }

    @ViewBuilder
    private func button(for key: Key) -> some View {
        switch key {
        case .digit(let digit):
            keyButton(Text("\(digit)"), accessibility: "\(digit)") { append(String(digit)) }
                .disabled(!canAppendDigit)
        case .comma:
            keyButton(Text(","), accessibility: String(localized: "Komma"), isSecondary: true) {
                text = (text.isEmpty ? "0" : text) + ","
            }
            .disabled(text.contains(",") || maxFractionDigits == 0)
        case .delete:
            keyButton(Image(systemName: "delete.left.fill"), accessibility: String(localized: "Löschen"), isSecondary: true) {
                _ = text.popLast()
            }
            .disabled(text.isEmpty)
        }
    }

    private var canAppendDigit: Bool {
        let parts = text.split(separator: ",", omittingEmptySubsequences: false)
        if parts.count == 2 { return parts[1].count < maxFractionDigits }
        return text.count < maxIntegerDigits
    }

    private func append(_ digit: String) {
        guard canAppendDigit else { return }
        // Führende Null ersetzen: „0“ + „7“ = „7“, „0,“ bleibt.
        text = text == "0" ? digit : text + digit
    }

    private func keyButton(
        _ label: some View,
        accessibility: String,
        isSecondary: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label
                .font(.gravity(size: 26, weight: .semibold, design: .rounded))
                .foregroundStyle(isSecondary ? GravityColor.textSecondary : GravityColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(
                    isSecondary ? GravityColor.background : GravityColor.surface,
                    in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous)
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accessibility))
    }

    /// Zahl aus dem eingegebenen Text, `nil` bei leerer Eingabe.
    public static func value(of text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }

    /// Text für einen vorhandenen Wert, z. B. 78.4 → „78,4“.
    public static func text(for value: Double?, maxFractionDigits: Int = 1) -> String {
        guard let value, value > 0 else { return "" }
        let factor = pow(10, Double(maxFractionDigits))
        let rounded = (value * factor).rounded() / factor
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(format: "%.\(maxFractionDigits)f", rounded).replacingOccurrences(of: ".", with: ",")
    }
}

/// Große Zahl mit Einheit über einem Ziffernfeld, z. B. „78,4 kg“.
public struct BigValueDisplay: View {
    private let text: String
    private let unit: String
    private let placeholder: String
    private let caption: String?

    public init(text: String, unit: String, placeholder: String = "–", caption: String? = nil) {
        self.text = text
        self.unit = unit
        self.placeholder = placeholder
        self.caption = caption
    }

    public var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(text.isEmpty ? placeholder : text)
                    .font(.gravity(size: 64, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(text.isEmpty ? GravityColor.textTertiary : GravityColor.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: text)
                Text(unit)
                    .font(.gravity(.title2, weight: .semibold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            if let caption {
                Text(caption)
                    .font(.gravity(.subheadline))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    @Previewable @State var text = "78,4"
    VStack(spacing: 24) {
        BigValueDisplay(text: text, unit: "kg", caption: "Letztes Mal 78,6")
        DecimalKeypad(text: $text)
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}
