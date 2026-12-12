import SwiftUI

/// Zeitraum-Umschalter unter einem Detail-Diagramm: 7 T / 30 T / 3 M / 1 J / Alles als Text-Reiter,
/// der gewählte ist weiß und unterstrichen. Seitlich wischen blättert einen Zeitraum zurück oder vor.
public struct TimeRangeBar: View {
    @Binding private var selection: TimeRangeSelection
    private let ranges: [TimeRange]
    @Namespace private var underline

    /// - Parameter ranges: Angebotene Zeiträume, standardmäßig alle.
    public init(selection: Binding<TimeRangeSelection>, ranges: [TimeRange] = TimeRange.allCases) {
        _selection = selection
        self.ranges = ranges
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(ranges) { range in
                rangeButton(range)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(GravityColor.hairline)
                .frame(height: 1)
        }
        .contentShape(.rect)
        // Wischen nach rechts = früher, nach links = später, wie beim Blättern im Kalender.
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    withAnimation(.snappy) {
                        if value.translation.width > 0, selection.canStepBack {
                            selection.stepBack()
                        } else if value.translation.width < 0, selection.canStepForward {
                            selection.stepForward()
                        }
                    }
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Früherer Zeitraum")) {
            if selection.canStepBack { selection.stepBack() }
        }
        .accessibilityAction(named: Text("Späterer Zeitraum")) {
            if selection.canStepForward { selection.stepForward() }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func rangeButton(_ range: TimeRange) -> some View {
        let isSelected = selection.range == range
        return Button {
            withAnimation(.snappy) { selection.range = range }
        } label: {
            Text(range.shortTitle)
                .font(.gravity(.subheadline, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? GravityColor.textPrimary : GravityColor.textSecondary)
                .lineLimit(1)
                .fixedSize()
                .frame(maxWidth: .infinity, minHeight: 38)
                .overlay(alignment: .bottom) {
                    if isSelected {
                        Capsule()
                            .fill(GravityColor.textPrimary)
                            .frame(height: 2)
                            .padding(.horizontal, GravitySpacing.xSmall)
                            .matchedGeometryEffect(id: "underline", in: underline)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
