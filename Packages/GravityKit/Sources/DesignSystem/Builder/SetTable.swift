import SwiftUI
import UIKit

/// Spaltenbreiten der Satz-Tabelle, damit Kopf und Zeilen exakt übereinander stehen.
public enum SetTableLayout {
    public static let numberWidth: CGFloat = 40
    public static let spacing: CGFloat = GravitySpacing.xSmall
    public static let rowHeight: CGFloat = 44
}

/// Kopfzeile der Satz-Tabelle, z. B. „SATZ · KG · WDH.“.
public struct SetTableHeader: View {
    private let columns: [String]

    public init(columns: [String]) {
        self.columns = columns
    }

    public var body: some View {
        HStack(spacing: SetTableLayout.spacing) {
            Text("SATZ")
                .frame(width: SetTableLayout.numberWidth)
            ForEach(columns, id: \.self) { column in
                Text(column.uppercased())
                    .frame(maxWidth: .infinity)
            }
        }
        .font(.gravity(.caption, weight: .semibold))
        .foregroundStyle(GravityColor.textTertiary)
        .accessibilityHidden(true)
    }
}

/// Runde Satznummer; Aufwärm-, Drop- und Versagenssätze zeigen einen Buchstaben in eigener Farbe.
public struct SetNumberBadge: View {
    private let label: String
    private let color: Color

    public init(_ label: String, color: Color = GravityColor.textPrimary) {
        self.label = label
        self.color = color
    }

    public var body: some View {
        Text(label)
            .font(.gravity(.body, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(color)
            .frame(width: SetTableLayout.numberWidth, height: SetTableLayout.numberWidth)
            .overlay(Circle().strokeBorder(GravityColor.hairline, lineWidth: 1.5))
            .contentShape(.circle)
    }
}

/// Eingabefeld einer Tabellenzelle: Zahl groß, Einheit grau dahinter.
public struct SetValueField: View {
    private let placeholder: String
    private let unit: String
    private let keyboard: UIKeyboardType
    @Binding private var text: String
    @FocusState private var isFocused: Bool

    public init(_ placeholder: String, text: Binding<String>, unit: String, keyboard: UIKeyboardType = .decimalPad) {
        self.placeholder = placeholder
        _text = text
        self.unit = unit
        self.keyboard = keyboard
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            TextField(placeholder, text: $text)
                .focused($isFocused)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .font(.gravity(.title3, weight: .semibold))
                .monospacedDigit()
                .fixedSize()
            Text(unit)
                .font(.gravity(.title3))
                .foregroundStyle(GravityColor.textTertiary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, minHeight: SetTableLayout.rowHeight)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isFocused ? AnyShapeStyle(TintShapeStyle.tint) : AnyShapeStyle(GravityColor.hairline), lineWidth: 1.5)
        )
        .contentShape(.rect)
        .onTapGesture { isFocused = true }
    }
}
