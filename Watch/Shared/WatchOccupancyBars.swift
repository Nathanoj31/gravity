import SwiftUI

/// Balken über den Tag; die laufende Stunde leuchtet, vorbei ist etwas kräftiger als erwartet.
struct OccupancyBars: View {
    let bars: [WatchGymStatus.Bar]

    var body: some View {
        GeometryReader { proxy in
            let peak = max(bars.map(\.percentage).max() ?? 1, 1)
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(bars) { bar in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(WatchColor.occupancy.opacity(opacity(bar.phase)))
                        .shadow(color: bar.phase == .current ? WatchColor.occupancy : .clear, radius: 5)
                        .frame(height: max(proxy.size.height * CGFloat(bar.percentage) / CGFloat(peak), 3))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }

    private func opacity(_ phase: WatchGymStatus.Phase) -> Double {
        switch phase {
        case .current: 1
        case .past: 0.55
        case .upcoming: 0.32
        case .typical: 0.2
        }
    }
}
