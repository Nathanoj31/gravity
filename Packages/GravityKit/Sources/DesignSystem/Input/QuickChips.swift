import SwiftUI

/// Vorschlags-Chip für die schnelle Eingabe, z. B. „Wie letztes Mal“ oder „+2,5 kg“ (WO-04).
public struct SuggestionChip: View {
    private let title: String
    private let systemImage: String?
    private let action: @MainActor () -> Void

    public init(_ title: String, systemImage: String? = nil, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: GravitySpacing.xxSmall) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .lineLimit(1)
            }
            .font(.gravity(.footnote, weight: .semibold))
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, 6)
            .background(GravityColor.surfaceElevated, in: .capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(GravityColor.textPrimary)
    }
}

/// RIR mit einem Tipp (WO-03): 0, 1, 2, 3, 4+. Erneuter Tipp auf den gewählten Wert leert ihn.
///
/// Große, gleich breite Felder über die ganze Zeile, damit sie im Gym auch mit zittrigen Fingern
/// sicher zu treffen sind. Die Auswahl ist weiß gefüllt und damit auf einen Blick erkennbar.
public struct RIRPicker: View {
    public static let values = [0, 1, 2, 3, 4]

    private let value: Int?
    private let onSelect: @MainActor (Int?) -> Void

    public init(value: Int?, onSelect: @escaping @MainActor (Int?) -> Void) {
        self.value = value
        self.onSelect = onSelect
    }

    /// Kleine Reihe ohne Überschrift (Variante 4A): „RIR 0 1 2 3 4+“, halb so hoch wie früher.
    public var body: some View {
        HStack(spacing: 6) {
            Text("RIR")
                .font(.gravity(.caption, weight: .semibold))
                .foregroundStyle(GravityColor.textTertiary)
                .padding(.trailing, 2)
                .accessibilityLabel("Wiederholungen in Reserve")
            ForEach(Self.values, id: \.self) { option in
                optionButton(option)
            }
        }
        .sensoryFeedback(.selection, trigger: value)
    }

    private func optionButton(_ option: Int) -> some View {
        let isSelected = option == value
        return Button {
            onSelect(isSelected ? nil : option)
        } label: {
            Text(option == 4 ? "4+" : "\(option)")
                .font(.gravity(.subheadline, weight: .bold).monospacedDigit())
                .foregroundStyle(isSelected ? GravityColor.background : GravityColor.textSecondary)
                .frame(width: 38, height: 32)
                .background(isSelected ? GravityColor.textPrimary : GravityColor.surfaceElevated, in: .capsule)
                // Trefferfläche bleibt 44 pt hoch, auch wenn die Kapsel kleiner aussieht.
                .frame(height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.snappy, value: isSelected)
        .accessibilityLabel(Text("RIR \(option == 4 ? "4 oder mehr" : "\(option)")"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    VStack(alignment: .leading) {
        HStack {
            SuggestionChip("Wie letztes Mal", systemImage: "clock.arrow.circlepath") {}
            SuggestionChip("+2,5 kg") {}
        }
        RIRPicker(value: 2) { _ in }
    }
    .padding()
    .background(GravityColor.surface)
    .gravityTheme()
}
