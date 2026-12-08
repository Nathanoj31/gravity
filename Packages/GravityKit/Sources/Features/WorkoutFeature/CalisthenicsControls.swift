import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Griff und Band einer Körpergewichtsübung als Kapseln in der Übungskarte (CA-04, CA-07).
///
/// Ein Tipp öffnet die Auswahl; sie gilt für alle offenen Sätze der Übung. Eine angelegte Weste
/// erscheint als ruhige Kapsel, abgelegt wird sie oben im Training.
struct CalisthenicsChipRow: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise

    private var kind: ExerciseKind {
        entry.exercise?.kind ?? .weightReps
    }

    var body: some View {
        if kind.isCalisthenics {
            HStack(spacing: GravitySpacing.xSmall) {
                gripMenu
                if kind.supportsBand {
                    bandMenu
                }
                if kind.supportsWornLoad, let load = editor.wornLoad {
                    CardChip(title: WornLoadText.title(load), systemImage: WornLoadText.icon(load.kind))
                        .accessibilityLabel(Text("\(load.kind.displayName) angelegt"))
                }
            }
        }
    }

    private var gripMenu: some View {
        let grip = editor.grip(for: entry)
        return Menu {
            Picker("Griff", selection: Binding { grip } set: { editor.setGrip($0, for: entry) }) {
                Text(Grip.standardName).tag(Grip?.none)
                ForEach(Grip.allCases, id: \.self) { Text($0.displayName).tag(Grip?.some($0)) }
            }
        } label: {
            CardChip(title: Grip.displayName(grip), systemImage: "hand.raised")
        }
        .accessibilityLabel(Text("Griff: \(Grip.displayName(grip))"))
    }

    private var bandMenu: some View {
        let band = editor.band(for: entry)
        return Menu {
            Picker("Band", selection: Binding { band } set: { editor.setBand($0, for: entry) }) {
                Text("Ohne Band").tag(ResistanceBand?.none)
                ForEach(ResistanceBand.allCases, id: \.self) { band in
                    Text("\(band.displayName) · ca. \(GravityFormat.weight(band.assistKilograms))").tag(ResistanceBand?.some(band))
                }
            }
        } label: {
            BandChip(band: band)
        }
        .accessibilityLabel(Text(band.map { "Band \($0.displayName)" } ?? String(localized: "Ohne Band")))
    }
}

/// Kapsel für das Band: farbiger Punkt in Bandfarbe, sonst „Band“ mit Symbol.
struct BandChip: View {
    let band: ResistanceBand?

    var body: some View {
        HStack(spacing: 6) {
            if let band {
                Circle()
                    .fill(band.color)
                    .frame(width: 10, height: 10)
                Text("−\(GravityFormat.weight(band.assistKilograms))")
                    .monospacedDigit()
            } else {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                Text("Band")
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(GravityColor.textSecondary)
        .lineLimit(1)
        .padding(.horizontal, GravitySpacing.small)
        .padding(.vertical, 7)
        .background(GravityColor.surfaceElevated, in: .capsule)
    }
}

/// Einträge im Langdruck-Menü des Hakens: Griff nur für diesen Satz und „mit Schwung“ (CA-07, CA-08).
struct SetTechniqueMenuItems: View {
    let editor: WorkoutEditor
    let group: SetGroup

    var body: some View {
        let quality = editor.quality(of: group)
        Toggle(isOn: Binding { quality == .kipping } set: { editor.setQuality($0 ? .kipping : .clean, for: group) }) {
            Label("Mit Schwung/Kipping", systemImage: "wind")
        }
        Picker(selection: Binding { group.userSets.first?.technique.grip } set: { editor.setGrip($0, for: group) }) {
            Text(Grip.standardName).tag(Grip?.none)
            ForEach(Grip.allCases, id: \.self) { Text($0.displayName).tag(Grip?.some($0)) }
        } label: {
            Label("Griff für diesen Satz", systemImage: "hand.raised")
        }
        .pickerStyle(.menu)
    }
}

/// Kleine Kapseln unter einem Satz: „Kipping“ und ein abweichender Griff. Ein Tipp nimmt die Markierung zurück.
struct SetTechniqueChips: View {
    let editor: WorkoutEditor
    let entry: WorkoutExercise
    let group: SetGroup

    var body: some View {
        let technique = group.userSets.first?.technique ?? .standard
        let entryGrip = editor.grip(for: entry)
        if technique.quality == .kipping || technique.grip != entryGrip {
            HStack(spacing: GravitySpacing.xSmall) {
                if technique.quality == .kipping {
                    removableChip(RepQuality.kipping.shortName) { editor.setQuality(.clean, for: group) }
                        .accessibilityLabel(Text("Mit Kipping, Markierung entfernen"))
                }
                if technique.grip != entryGrip {
                    removableChip(Grip.displayName(technique.grip)) { editor.setGrip(entryGrip, for: group) }
                        .accessibilityLabel(Text("\(Grip.displayName(technique.grip)), zurück auf Griff der Übung"))
                }
            }
        }
    }

    private func removableChip(_ title: String, action: @escaping @MainActor () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GravityColor.textSecondary)
            .padding(.horizontal, GravitySpacing.small)
            .padding(.vertical, 5)
            .background(GravityColor.surfaceElevated, in: .capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Weste oder Gürtel anlegen bzw. ablegen, im „…“-Menü des Trainings (CA-06).
struct WornLoadMenuItems: View {
    let editor: WorkoutEditor

    /// Übliche Westen-Gewichte; beim Gürtel ändert man die Last je Satz ohnehin im Feld.
    static let vestWeights: [Double] = [5, 8, 10, 15, 20, 25, 30]
    static let beltWeights: [Double] = [5, 10, 15, 20, 25, 30, 40]

    var body: some View {
        if let load = editor.wornLoad {
            Button("\(WornLoadText.title(load)) ablegen", systemImage: "minus.circle") { editor.putOn(nil) }
        }
        ForEach(WornLoadKind.allCases, id: \.self) { kind in
            Menu {
                ForEach(kind == .vest ? Self.vestWeights : Self.beltWeights, id: \.self) { kilograms in
                    Button(GravityFormat.weight(kilograms)) { editor.putOn(WornLoad(kind: kind, kilograms: kilograms)) }
                }
            } label: {
                Label(String(localized: "\(kind.displayName) anlegen"), systemImage: WornLoadText.icon(kind))
            }
        }
    }
}

/// Texte und Symbole für Weste und Gürtel.
enum WornLoadText {
    static func title(_ load: WornLoad) -> String {
        "\(load.kind.displayName) \(GravityFormat.weight(load.kilograms))"
    }

    static func icon(_ kind: WornLoadKind) -> String {
        switch kind {
        case .vest: "tshirt"
        case .belt: "figure.strengthtraining.functional"
        }
    }
}
