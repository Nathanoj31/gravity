import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Formular „Alle Maße eintragen“: Gewicht, Körperfett, alle Umfänge und eigene Maße auf einmal,
/// mit einem gemeinsamen Datum (BO-01, BO-02). Leere Felder werden nicht gespeichert.
struct MeasurementBatchSheet: View {
    /// Reihen in der angezeigten Reihenfolge; der letzte Wert dient als Platzhalter.
    let series: [MeasurementSeries]
    let latestValue: (MeasurementSeries) -> Double?
    let onSave: (_ values: [MeasurementSeries: Double], _ date: Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var values: [MeasurementSeries: Double] = [:]
    @State private var date = Date.now
    @FocusState private var focused: MeasurementSeries?

    var body: some View {
        NavigationStack {
            GravityForm {
                Section {
                    DatePicker("Datum", selection: $date, in: ...Date.now)
                } footer: {
                    Text("Nur ausgefüllte Felder werden gespeichert. Grau steht der letzte Wert.")
                }
                Section("Gewicht & Körperfett") {
                    ForEach(series.filter { $0.kind.unit != .centimeters }) { row(for: $0) }
                }
                Section("Umfänge") {
                    ForEach(series.filter { $0.kind.unit == .centimeters }) { row(for: $0) }
                }
            }
            .navigationTitle("Alle Maße eintragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        onSave(values.filter { $0.value > 0 }, date)
                        dismiss()
                    }
                    .disabled(!values.values.contains { $0 > 0 })
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(nextSeries == nil ? "Fertig" : "Weiter") {
                        focused = nextSeries
                    }
                }
            }
        }
        .presentationDetents([.large])
        .gravitySheet()
    }

    private func row(for series: MeasurementSeries) -> some View {
        HStack(spacing: GravitySpacing.xSmall) {
            Text(series.title)
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: GravitySpacing.xSmall)
            TextField(placeholder(for: series), value: binding(for: series), format: .number.locale(GravityFormat.locale))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .focused($focused, equals: series)
                .frame(maxWidth: 96)
            Text(series.unitSymbol)
                .foregroundStyle(GravityColor.textSecondary)
                .frame(width: 28, alignment: .leading)
        }
    }

    /// Das Feld nach dem aktuell gewählten, für „Weiter“ über der Tastatur.
    private var nextSeries: MeasurementSeries? {
        guard let focused, let index = series.firstIndex(of: focused), index + 1 < series.count else { return nil }
        return series[index + 1]
    }

    private func placeholder(for series: MeasurementSeries) -> String {
        guard let last = latestValue(series) else { return "–" }
        return GravityFormat.number(last * series.displayFactor, maxFractionDigits: 1)
    }

    /// Eingabe in der Anzeigeeinheit, gespeichert in kg bzw. cm oder %.
    private func binding(for series: MeasurementSeries) -> Binding<Double?> {
        let factor = series.displayFactor
        return Binding {
            values[series].map { ($0 * factor * 100).rounded() / 100 }
        } set: { newValue in
            values[series] = newValue.map { $0 / factor }
        }
    }
}
