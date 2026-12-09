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

    var resolvedSeries: MeasurementSeries? {
        if let series { return series }
        let name = newCustomName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : .custom(name)
    }

    var isValid: Bool {
        resolvedSeries != nil && (value ?? 0) > 0
    }
}

/// Eingabe eines Messwerts: große Zahl über einem eigenen Ziffernfeld, darunter das Datum.
/// Der letzte Wert steht grau als Platzhalter (Variante 7A vom 09.12.2026).
struct MeasurementEntrySheet: View {
    @State private var entry: MeasurementEntry
    @State private var text: String
    /// Letzter Wert in der Anzeigeeinheit, nur bei neuen Einträgen.
    private let previousText: String
    let onSave: (MeasurementEntry) -> Void
    @Environment(\.dismiss) private var dismiss

    init(entry: MeasurementEntry, onSave: @escaping (MeasurementEntry) -> Void) {
        let factor = (entry.series ?? .custom("")).displayFactor
        let shown = entry.value.map { $0 * factor }
        _entry = State(initialValue: entry)
        // Beim Bearbeiten steht der Wert im Feld, bei neuen Einträgen nur als Platzhalter.
        _text = State(initialValue: entry.measurement != nil ? DecimalKeypad.text(for: shown) : "")
        previousText = entry.measurement == nil ? DecimalKeypad.text(for: shown) : ""
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: GravitySpacing.large) {
                if entry.series == nil {
                    GravityPanel {
                        PanelTextField(String(localized: "Name, z. B. Unterarm links"), text: $entry.newCustomName)
                    }
                }
                Spacer(minLength: 0)
                BigValueDisplay(
                    text: text,
                    unit: unitLabel,
                    placeholder: previousText.isEmpty ? "0" : previousText,
                    caption: previousText.isEmpty ? nil : String(localized: "Letztes Mal \(previousText) \(unitLabel)")
                )
                DatePicker("Datum", selection: $entry.date, in: ...Date.now)
                    .datePickerStyle(.compact)
                    .foregroundStyle(GravityColor.textSecondary)
                    .padding(.horizontal, GravitySpacing.medium)
                    .frame(minHeight: 48)
                    .panelSurface()
                DecimalKeypad(text: $text, maxIntegerDigits: 3, maxFractionDigits: entry.series?.kind.unit == .kilograms ? 2 : 1)
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.medium)
            .background(GravityColor.background)
            .navigationTitle(entry.resolvedSeries?.title ?? String(localized: "Eigenes Maß"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Sichern", isEnabled: isValid) {
                    entry.series = entry.resolvedSeries
                    entry.value = DecimalKeypad.value(of: text).map { $0 / displayFactor }
                    onSave(entry)
                    dismiss()
                }
            }
        }
        .gravityFormSheet()
    }

    private var isValid: Bool {
        entry.resolvedSeries != nil && (DecimalKeypad.value(of: text) ?? 0) > 0
    }

    /// Gewicht wird in der gewählten Einheit eingegeben und in kg gespeichert (SE-01).
    private var displayFactor: Double {
        (entry.series ?? .custom("")).displayFactor
    }

    private var unitLabel: String {
        (entry.series ?? .custom("")).unitSymbol
    }
}
