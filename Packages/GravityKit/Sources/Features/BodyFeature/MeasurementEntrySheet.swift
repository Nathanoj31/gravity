import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Eingabe für einen neuen oder bearbeiteten Messwert.
struct MeasurementEntry: Identifiable {
    let id = UUID()
    var series: MeasurementSeries?
    var measurement: BodyMeasurement?
    var value: Double?
    var date: Date = .now
    /// Name eines neuen eigenen Maßes, solange `series` noch fehlt.
    var newCustomName = ""

    init(series: MeasurementSeries, value: Double? = nil) {
        self.series = series
        self.value = value
    }

    init(series: MeasurementSeries, measurement: BodyMeasurement) {
        self.series = series
        self.measurement = measurement
        self.value = measurement.value
        self.date = measurement.date
    }

    /// Neues eigenes Maß, z. B. „Unterarm links“ (BO-02).
    static func newCustom() -> MeasurementEntry {
        var entry = MeasurementEntry(series: .custom(""))
        entry.series = nil
        return entry
    }

    var unit: BodyMeasurementUnit {
        series?.kind.unit ?? .centimeters
    }

    var resolvedSeries: MeasurementSeries? {
        if let series { return series }
        let name = newCustomName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : .custom(name)
    }

    var isValid: Bool {
        resolvedSeries != nil && (value ?? 0) > 0
    }
}

/// Formular für einen Messwert mit Datum.
struct MeasurementEntrySheet: View {
    @State private var entry: MeasurementEntry
    let onSave: (MeasurementEntry) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isValueFocused: Bool

    init(entry: MeasurementEntry, onSave: @escaping (MeasurementEntry) -> Void) {
        _entry = State(initialValue: entry)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                if entry.series == nil {
                    Section("Name") {
                        TextField("z. B. Unterarm links", text: $entry.newCustomName)
                    }
                }
                Section {
                    HStack {
                        TextField("Wert", value: $entry.value, format: .number.locale(GravityFormat.locale))
                            .keyboardType(.decimalPad)
                            .focused($isValueFocused)
                            .font(.title2.weight(.semibold))
                            .monospacedDigit()
                        Text(unitLabel)
                            .foregroundStyle(GravityColor.textSecondary)
                    }
                    DatePicker("Datum", selection: $entry.date, in: ...Date.now)
                }
            }
            .scrollContentBackground(.hidden)
            .background(GravityColor.background)
            .navigationTitle(entry.resolvedSeries?.title ?? "Eigenes Maß")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") {
                        entry.series = entry.resolvedSeries
                        onSave(entry)
                        dismiss()
                    }
                    .disabled(!entry.isValid)
                }
            }
            .onAppear { isValueFocused = entry.series != nil }
        }
        .presentationDetents([.medium])
        .gravityTheme()
    }

    private var unitLabel: String {
        switch entry.unit {
        case .kilograms: "kg"
        case .percent: "%"
        case .centimeters: "cm"
        }
    }
}
