import SwiftUI

/// Zeitraum-Umschalter unter einem Detail-Diagramm: zurück, 7 T / 30 T / 3 M / 1 J / Alles, vor.
public struct TimeRangeBar: View {
    @Binding private var selection: TimeRangeSelection
    private let ranges: [TimeRange]

    /// - Parameter ranges: Angebotene Zeiträume, standardmäßig alle.
    public init(selection: Binding<TimeRangeSelection>, ranges: [TimeRange] = TimeRange.allCases) {
        _selection = selection
        self.ranges = ranges
    }

    public var body: some View {
        HStack(spacing: GravitySpacing.xSmall) {
            stepButton("Früherer Zeitraum", systemImage: "chevron.left", isEnabled: selection.canStepBack) {
                selection.stepBack()
            }

            HStack(spacing: 2) {
                ForEach(ranges) { range in
                    rangeButton(range)
                }
            }
            .padding(3)
            .background(GravityColor.surface.opacity(0.8), in: .capsule)

            stepButton("Späterer Zeitraum", systemImage: "chevron.right", isEnabled: selection.canStepForward) {
                selection.stepForward()
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func rangeButton(_ range: TimeRange) -> some View {
        let isSelected = selection.range == range
        return Button {
            withAnimation(.snappy) { selection.range = range }
        } label: {
            Text(range.shortTitle)
                .font(.subheadline.weight(isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? GravityColor.textPrimary : GravityColor.textSecondary)
                .lineLimit(1)
                .fixedSize()
                .frame(maxWidth: .infinity, minHeight: 32)
                .background {
                    if isSelected {
                        Capsule().fill(GravityColor.surfaceElevated)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func stepButton(_ title: LocalizedStringKey, systemImage: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.bold))
                .frame(width: 38, height: 38)
                .background(GravityColor.surface.opacity(0.8), in: .circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(isEnabled ? GravityColor.textPrimary : GravityColor.textTertiary)
        .disabled(!isEnabled)
        .accessibilityLabel(Text(title))
    }
}

#Preview {
    @Previewable @State var selection = TimeRangeSelection(range: .month)
    VStack {
        TimeRangeBar(selection: $selection)
        Text(GravityFormat.dateRange(selection.interval()))
            .foregroundStyle(GravityColor.textSecondary)
    }
    .padding()
    .background(GravityColor.hero)
    .gravityTheme()
}
