import SwiftUI
import WatchLink

/// GtG auf der Watch (Variante D „Großer Zähler“): Übung oben, groß „3/5“, Balken je Satz, −1 und +1.
/// Erscheint, solange kein Training läuft. Der Satz geht ans iPhone; ohne Verbindung wird er nachgereicht.
struct GtGWatchView: View {
    let model: WatchWorkoutModel
    let gtg: WatchGtGState

    private var done: Int { model.gtgDone }
    private var isComplete: Bool { done >= gtg.target }
    private var tint: Color { isComplete ? WatchColor.success : WatchColor.strength }

    private var count: some View {
        let doneText = Text(verbatim: "\(done)").foregroundStyle(isComplete ? WatchColor.success : .white)
        let targetText = Text(verbatim: "/\(gtg.target)")
            .font(.system(size: 32, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
        return Text("\(doneText)\(targetText)")
            .font(.system(size: 56, weight: .bold, design: .rounded))
            .contentTransition(.numericText())
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(gtg.exerciseName)
                .font(.headline)
                .foregroundStyle(WatchColor.strength)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            count
            HStack(spacing: 3) {
                ForEach(0..<gtg.target, id: \.self) { index in
                    Capsule()
                        .fill(index < done ? tint : WatchColor.tile)
                        .frame(height: 5)
                }
            }
            HStack(spacing: 6) {
                Button(action: model.undoGtGSet) {
                    Image(systemName: "minus")
                        .font(.headline)
                }
                .frame(width: 48)
                .disabled(done == 0)
                .accessibilityLabel(Text("Letzten Satz zurücknehmen"))
                Button(action: model.logGtGSet) {
                    Text(verbatim: "+1")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .tint(isComplete ? WatchColor.tile : WatchColor.accent)
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text("Einen Satz \(gtg.exerciseName) zählen"))
            }
            Text("\(gtg.repsPerSet) Wdh. je Satz")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .monospacedDigit()
        .animation(.snappy, value: done)
    }
}
