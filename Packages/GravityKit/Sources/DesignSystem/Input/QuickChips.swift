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
            .font(.footnote.weight(.semibold))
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

    public var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text("Wdh. in Reserve (RIR)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(GravityColor.textSecondary)
            HStack(spacing: GravitySpacing.xxSmall) {
                ForEach(Self.values, id: \.self) { option in
                    optionButton(option)
                }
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
                .font(.system(.headline, design: .rounded).weight(.bold).monospacedDigit())
                .foregroundStyle(isSelected ? GravityColor.background : GravityColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(isSelected ? GravityColor.textPrimary : GravityColor.surfaceElevated, in: .capsule)
                .contentShape(.capsule)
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
