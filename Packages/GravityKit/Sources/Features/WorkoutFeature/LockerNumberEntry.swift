import DesignSystem
import SwiftUI
import WorkoutSession

/// Spindnummer groß anzeigen und über ein eigenes Ziffernfeld eingeben (WO-02).
/// Wird beim Start und beim Ändern im laufenden Training genutzt.
struct LockerNumberEntry: View {
    @Binding var number: String
    /// Spindnummern sind kurz; mehr Stellen wären ein Tippfehler.
    static let maxDigits = 5

    var body: some View {
        VStack(spacing: GravitySpacing.large) {
            LockerNumberDisplay(number: number)
            LockerNumberPad(number: $number, maxDigits: Self.maxDigits)
        }
    }
}

/// Große Anzeige der Spindnummer.
struct LockerNumberDisplay: View {
    let number: String
    var caption = "Spindnummer"

    var body: some View {
        VStack(spacing: GravitySpacing.xSmall) {
            Label(caption, systemImage: "lock.fill")
                .font(.headline)
                .foregroundStyle(GravityColor.textSecondary)
            Text(number.isEmpty ? "–" : number)
                .font(.system(size: 96, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(number.isEmpty ? GravityColor.textTertiary : GravityColor.textPrimary)
                .contentTransition(.numericText())
                .animation(.snappy, value: number)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Ziffernfeld im Stil eines Telefon-Tastenfelds: 1–9, darunter Leeren, 0, Löschen.
struct LockerNumberPad: View {
    @Binding var number: String
    let maxDigits: Int

    private let rows: [[Key]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.clear, .digit(0), .delete],
    ]

    private enum Key: Hashable {
        case digit(Int)
        case clear
        case delete
    }

    var body: some View {
        VStack(spacing: GravitySpacing.small) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: GravitySpacing.small) {
                    ForEach(row, id: \.self) { key in
                        button(for: key)
                    }
                }
            }
        }
        .gravityHaptic(.selection, trigger: number)
    }

    @ViewBuilder
    private func button(for key: Key) -> some View {
        switch key {
        case .digit(let digit):
            keyButton(label: Text("\(digit)"), accessibility: "\(digit)") {
                guard number.count < maxDigits else { return }
                number.append(String(digit))
            }
            .disabled(number.count >= maxDigits)
        case .clear:
            keyButton(label: Text("C"), accessibility: String(localized: "Leeren"), isSecondary: true) {
                number = ""
            }
            .disabled(number.isEmpty)
        case .delete:
            keyButton(label: Image(systemName: "delete.left.fill"), accessibility: String(localized: "Löschen"), isSecondary: true) {
                _ = number.popLast()
            }
            .disabled(number.isEmpty)
        }
    }

    private func keyButton(
        label: some View,
        accessibility: String,
        isSecondary: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(isSecondary ? GravityColor.textSecondary : GravityColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(
                    isSecondary ? GravityColor.background : GravityColor.surface,
                    in: .rect(cornerRadius: GravityRadius.quickAccess, style: .continuous)
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(accessibility))
    }
}

/// Spindnummer im laufenden Training ändern, im selben Vollbild-Stil wie beim Start.
struct LockerEditSheet: View {
    let editor: WorkoutEditor
    @Environment(\.dismiss) private var dismiss
    @State private var number: String

    init(editor: WorkoutEditor) {
        self.editor = editor
        _number = State(initialValue: editor.workout.lockerNumber ?? "")
    }

    var body: some View {
        NavigationStack {
            VStack {
                Spacer(minLength: 0)
                LockerNumberEntry(number: $number)
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.large)
            .background(GravityColor.background)
            .navigationTitle("Spind")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        editor.updateLockerNumber(number)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
        .gravityTheme()
    }
}

#Preview {
    @Previewable @State var number = "112"
    LockerNumberEntry(number: $number)
        .padding()
        .background(GravityColor.background)
        .gravityTheme()
}
