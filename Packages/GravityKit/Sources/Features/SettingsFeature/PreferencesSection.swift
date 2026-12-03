import DesignSystem
import SwiftUI

/// Einheiten und Akzentfarbe (SE-01, SE-02).
struct PreferencesSection: View {
    @AppStorage(GravityUnits.weightKey) private var weightUnit = WeightUnit.kilograms
    @AppStorage(GravityUnits.distanceKey) private var distanceUnit = DistanceUnit.kilometers
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.red

    var body: some View {
        Section {
            Picker("Gewicht", selection: $weightUnit) {
                ForEach(WeightUnit.allCases) { Text($0.symbol).tag($0) }
            }
            Picker("Distanz", selection: $distanceUnit) {
                ForEach(DistanceUnit.allCases) { Text($0.symbol).tag($0) }
            }
            Picker("Akzentfarbe", selection: $accent) {
                ForEach(AccentChoice.allCases) { choice in
                    Label {
                        Text(choice.name)
                    } icon: {
                        Image(systemName: "circle.fill").foregroundStyle(choice.color)
                    }
                    .tag(choice)
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text("Darstellung")
        } footer: {
            Text("Gespeichert wird immer in kg und km. Die Umrechnung betrifft nur Anzeige und Eingabe.")
        }
    }
}
