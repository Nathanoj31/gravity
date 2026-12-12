import DesignSystem
import Domain
import Persistence
import SwiftUI

/// „Alle Maße eintragen“ Schritt für Schritt: je Maß eine große Zahl über dem Ziffernfeld,
/// mit „Überspringen“ und „Weiter“ (BO-01, BO-02; Variante 6B vom 09.12.2026).
/// Alle Werte bekommen dasselbe Datum, übersprungene Maße werden nicht gespeichert.
struct MeasurementBatchSheet: View {
    /// Reihen in der angezeigten Reihenfolge; der letzte Wert dient als Platzhalter.
    let series: [MeasurementSeries]
    let latestValue: (MeasurementSeries) -> Double?
    let onSave: (_ values: [MeasurementSeries: Double], _ date: Date) -> Void

    @Environment(\.dismiss) private var dismiss
    /// Eingaben je Maß als Text in der Anzeigeeinheit (z. B. „78,4“).
    @State private var texts: [MeasurementSeries: String] = [:]
    @State private var index = 0
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.large) {
                progressHeader
                Spacer(minLength: 0)
                BigValueDisplay(
                    text: texts[current] ?? "",
                    unit: current.unitSymbol,
                    placeholder: previousText(for: current) ?? "0",
                    caption: previousText(for: current).map { String(localized: "Letztes Mal \($0) \(current.unitSymbol)") }
                )
                DecimalKeypad(text: textBinding, maxIntegerDigits: 3, maxFractionDigits: current.kind.unit == .kilograms ? 2 : 1)
                HStack(spacing: GravitySpacing.small) {
                    PrimaryActionButton(String(localized: "Zurück"), isProminent: false) { goBack() }
                        .disabled(isFirst)
                    PrimaryActionButton(nextTitle) {
                        isLast ? save() : advance()
                    }
                    .disabled(isLast && savedValues.isEmpty)
                }
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.medium)
            .background(GravityColor.background)
            .animation(.snappy, value: index)
            .navigationTitle("Alle Maße eintragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern", isEnabled: !savedValues.isEmpty) { save() }
            }
        }
        .gravityFormSheet()
    }

    // MARK: Kopf

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text(current.title)
                    .font(.gravity(.title3, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .contentTransition(.opacity)
                Spacer()
                Text("\(index + 1) von \(series.count)")
                    .font(.gravity(.subheadline))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textSecondary)
            }
            MiniProgressBar(fraction: Double(index + 1) / Double(max(series.count, 1)), color: GravityColor.Data.body, height: 6)
            DatePicker("Datum", selection: $date, in: ...Date.now)
                .datePickerStyle(.compact)
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
        }
        .padding(.top, GravitySpacing.small)
    }

    // MARK: Ablauf

    private var current: MeasurementSeries {
        series[min(index, series.count - 1)]
    }

    private var isFirst: Bool { index == 0 }

    /// „Überspringen“, solange für das aktuelle Maß nichts eingegeben ist.
    private var nextTitle: String {
        if isLast { return String(localized: "Sichern") }
        return (texts[current] ?? "").isEmpty ? String(localized: "Überspringen") : String(localized: "Weiter")
    }
    private var isLast: Bool { index >= series.count - 1 }

    private func advance() {
        if isLast { return }
        index += 1
    }

    private func goBack() {
        index = max(index - 1, 0)
    }

    private var textBinding: Binding<String> {
        let series = current
        return Binding {
            texts[series] ?? ""
        } set: {
            texts[series] = $0
        }
    }

    private func previousText(for series: MeasurementSeries) -> String? {
        guard let last = latestValue(series) else { return nil }
        let text = DecimalKeypad.text(for: last * series.displayFactor)
        return text.isEmpty ? nil : text
    }

    /// Eingegebene Werte, umgerechnet in kg bzw. cm oder %.
    private var savedValues: [MeasurementSeries: Double] {
        var result: [MeasurementSeries: Double] = [:]
        for (series, text) in texts {
            if let value = DecimalKeypad.value(of: text), value > 0 {
                result[series] = value / series.displayFactor
            }
        }
        return result
    }

    private func save() {
        let values = savedValues
        guard !values.isEmpty else { return }
        onSave(values, date)
        dismiss()
    }
}
