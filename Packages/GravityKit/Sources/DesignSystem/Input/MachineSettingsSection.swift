import Domain
import SwiftUI

/// Formular-Abschnitt für Geräte-Einstellungen wie „Sitz 4“ oder „Lehne 2“ (EX-12).
///
/// Jede Zeile hat links den Namen und rechts den Wert. Neue Zeilen kommen über „Einstellung hinzufügen“
/// mit üblichen Namen als Vorschlag. Leere Zeilen werden beim Speichern verworfen.
public struct MachineSettingsSection: View {
    @Binding private var settings: MachineSettings
    @FocusState private var focusedID: MachineSettings.Item.ID?

    public init(settings: Binding<MachineSettings>) {
        _settings = settings
    }

    public var body: some View {
        Section {
            ForEach($settings.items) { $item in
                HStack(spacing: GravitySpacing.small) {
                    TextField("Name", text: $item.name)
                        .foregroundStyle(GravityColor.textSecondary)
                    TextField("Wert", text: $item.value)
                        .multilineTextAlignment(.trailing)
                        .font(.gravity(.body, weight: .semibold).monospacedDigit())
                        .focused($focusedID, equals: item.id)
                        .frame(maxWidth: 120)
                }
            }
            .onDelete { settings.items.remove(atOffsets: $0) }
            addMenu
        } header: {
            Text("Geräte-Einstellungen")
        } footer: {
            Text("Zum Beispiel Sitzhöhe oder Lehne. Erscheint im Training an der Übung und in der Pause davor.")
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(unusedSuggestions, id: \.self) { name in
                Button(name) { add(name) }
            }
            Button("Eigene Einstellung", systemImage: "pencil") { add("") }
        } label: {
            Label("Einstellung hinzufügen", systemImage: "plus")
        }
    }

    private var unusedSuggestions: [String] {
        let used = Set(settings.items.map { $0.name.lowercased() })
        return MachineSettings.suggestedNames.filter { !used.contains($0.lowercased()) }
    }

    private func add(_ name: String) {
        let item = MachineSettings.Item(name: name, value: "")
        settings.items.append(item)
        // Mit Namen geht es direkt beim Wert weiter; ohne Namen tippt man zuerst den Namen.
        if !name.isEmpty {
            focusedID = item.id
        }
    }
}

/// Kapsel mit den Geräte-Einstellungen, z. B. „Sitz 4 · Lehne 2“, für Übungskarte und Pause.
public struct MachineSettingsLabel: View {
    private let settings: MachineSettings

    public init(_ settings: MachineSettings) {
        self.settings = settings
    }

    public var body: some View {
        Label(settings.summary, systemImage: "slider.horizontal.3")
            .monospacedDigit()
            .accessibilityLabel(Text("Geräte-Einstellungen: \(settings.summary)"))
    }
}
