import SwiftUI

/// Auswahl als Reihe von Pillen: die gewählte weiß gefüllt, die übrigen grau.
/// Ersetzt segmentierte Picker in Übersichten, z. B. „Regeneration | Belastung“ oder Suchfilter.
/// Läuft die Reihe über, scrollt sie seitlich.
public struct PillSelector<Value: Hashable>: View {
    private let options: [Value]
    @Binding private var selection: Value
    private let title: (Value) -> String

    public init(_ options: [Value], selection: Binding<Value>, title: @escaping (Value) -> String) {
        self.options = options
        _selection = selection
        self.title = title
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: GravitySpacing.xSmall) {
                ForEach(options, id: \.self) { option in
                    pill(option)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .gravityHaptic(.selection, trigger: selection)
    }

    private func pill(_ option: Value) -> some View {
        let isSelected = option == selection
        return Button {
            withAnimation(.snappy) { selection = option }
        } label: {
            Text(title(option))
                .font(.gravity(.subheadline, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(isSelected ? Color.black : GravityColor.textPrimary)
                .padding(.horizontal, GravitySpacing.medium)
                .frame(minHeight: 36)
                .background(isSelected ? Color.white : GravityColor.surface, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var selection = "Regeneration"
    PillSelector(["Regeneration", "Belastung"], selection: $selection) { $0 }
        .padding()
        .background(GravityColor.background)
        .gravityTheme()
}
