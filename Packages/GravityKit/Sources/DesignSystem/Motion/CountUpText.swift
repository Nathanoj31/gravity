import SwiftUI

/// Text mit einer Zahl, die beim ersten Erscheinen von 0 hochzählt (Runde 5, Wahl 11B vom 13.12.2026),
/// z. B. „12,4 t“ oder „3.240 kg“. Einheiten und Text um die Zahl bleiben stehen.
///
/// Zählt nur, wenn sich die erste Zahl im Text sicher lesen lässt; Uhrzeiten („1:05 h“) und Texte ohne
/// Zahl erscheinen sofort. Bei „Bewegung reduzieren“ steht der Wert sofort da.
public struct CountUpText: View {
    private let text: String
    private let duration: Double

    @State private var progress: Double = 0
    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ text: String, duration: Double = 0.8) {
        self.text = text
        self.duration = duration
    }

    public var body: some View {
        Group {
            if let number = CountUpNumber(text) {
                CountingText(number: number, progress: progress)
            } else {
                Text(text)
            }
        }
        .accessibilityLabel(Text(text))
        .onAppear {
            guard !hasAppeared else { return }
            hasAppeared = true
            if reduceMotion || CountUpNumber(text) == nil {
                progress = 1
            } else {
                withAnimation(.easeOut(duration: duration)) { progress = 1 }
            }
        }
    }
}

/// Zeichnet den Text mit dem Anteil `progress` der Zahl; SwiftUI rechnet die Zwischenwerte.
/// `View` steht in einer Erweiterung, damit `animatableData` nicht an den Main Actor gebunden ist.
private struct CountingText: Animatable {
    let number: CountUpNumber
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
}

extension CountingText: View {
    var body: some View {
        Text(number.text(at: progress))
    }
}

/// Erste Zahl in einem Text im deutschen Format, mit dem Text davor und danach.
struct CountUpNumber: Equatable {
    let prefix: String
    let value: Double
    let fractionDigits: Int
    let usesGrouping: Bool
    let suffix: String

    init?(_ text: String) {
        // Uhrzeiten und Dauern mit Doppelpunkt nicht zählen, das sähe falsch aus.
        guard !text.contains(":"),
              let range = text.range(of: #"\d{1,3}(\.\d{3})+(,\d+)?|\d+(,\d+)?"#, options: .regularExpression)
        else { return nil }
        let raw = String(text[range])
        let fraction = raw.split(separator: ",", maxSplits: 1).dropFirst().first
        let normalized = raw.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value > 0 else { return nil }
        prefix = String(text[..<range.lowerBound])
        suffix = String(text[range.upperBound...])
        self.value = value
        fractionDigits = fraction?.count ?? 0
        usesGrouping = raw.contains(".")
    }

    /// Text beim Anteil `progress` (0…1) des Werts.
    func text(at progress: Double) -> String {
        let current = value * min(max(progress, 0), 1)
        let formatted = current.formatted(
            .number
                .precision(.fractionLength(fractionDigits))
                .grouping(usesGrouping ? .automatic : .never)
                .locale(Locale(identifier: "de_DE"))
        )
        return prefix + formatted + suffix
    }
}
