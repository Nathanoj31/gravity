import DesignSystem
import Domain
import Persistence
import SwiftUI
import WorkoutSession

/// Kopf des Live-Workouts im Bevel-Stil: links groß die Dauer und darunter der Trainingsname,
/// rechts Minimieren und „…“. Darunter eine Reihe ruhiger Kapseln (Spind, Sätze, Volumen).
///
/// „Beenden“ liegt bewusst nicht oben rechts neben „…“, wo man es mit verschwitzten Fingern leicht
/// erwischt, sondern im „…“-Menü, am Ende der Liste („Fertigstellen“) und in der Satzleiste,
/// sobald alles erledigt ist. Der Puls steht in der Satzleiste unten.
struct LiveWorkoutHeader: View {
    let editor: WorkoutEditor
    let onMinimize: @MainActor () -> Void
    let onFinish: @MainActor () -> Void

    @State private var isEditingLocker = false
    @State private var isEditingPartner = false
    @State private var partnerText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(editor.workout.startedAt, style: .timer)
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(subtitle)
                        .font(.headline)
                        .foregroundStyle(GravityColor.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: GravitySpacing.xSmall)
                CircleIconButton("Minimieren", systemImage: "chevron.down", action: onMinimize)
                actionsMenu
            }
            chips
        }
        .padding(.top, GravitySpacing.xSmall)
        .sheet(isPresented: $isEditingLocker) {
            LockerEditSheet(editor: editor)
        }
        .alert("Trainingspartner", isPresented: $isEditingPartner) {
            TextField("Name", text: $partnerText)
            Button("Abbrechen", role: .cancel) {}
            if editor.partnerName != nil {
                Button("Partner entfernen", role: .destructive) { editor.setPartner(nil) }
            }
            Button("Sichern") { editor.setPartner(partnerText) }
        } message: {
            Text("Jeder Satz bekommt eine zweite Zeile für deinen Partner. Seine Werte zählen nicht in deine Statistik.")
        }
    }

    private var subtitle: String {
        let title = editor.workout.displayTitle
        guard let partner = editor.partnerName else { return title }
        return String(localized: "\(title) · mit \(partner)")
    }

    private var actionsMenu: some View {
        Menu {
            Section {
                Button(editor.partnerName == nil ? "Trainingspartner hinzufügen" : "Trainingspartner ändern", systemImage: "person.2") {
                    partnerText = editor.partnerName ?? ""
                    isEditingPartner = true
                }
                Button(editor.workout.lockerNumber == nil ? "Spindnummer eintragen" : "Spindnummer ändern", systemImage: "lock") {
                    isEditingLocker = true
                }
            }
            Section {
                Button("Training beenden …", systemImage: "flag.checkered") { onFinish() }
            }
        } label: {
            CircleIconLabel(systemImage: "ellipsis")
        }
        .accessibilityLabel("Weitere Aktionen")
    }

    // MARK: Kapseln

    /// Spind, Satz-Fortschritt und Volumen als ruhige Kapseln wie Bevels „Notiz hinzufügen“.
    /// Passt nicht alles in eine Zeile, entfällt das Volumen, statt abzuschneiden.
    private var chips: some View {
        let groups = editor.exercises.flatMap(\.setGroups)
        let done = groups.count(where: \.isCompleted)
        let volume = editor.workout.totals.volume
        return ViewThatFits(in: .horizontal) {
            chipRow(groups: groups.count, done: done, volume: volume)
            chipRow(groups: groups.count, done: done, volume: nil)
        }
    }

    private func chipRow(groups: Int, done: Int, volume: Double?) -> some View {
        HStack(spacing: GravitySpacing.xSmall) {
            if let locker = editor.workout.lockerNumber {
                Button {
                    isEditingLocker = true
                } label: {
                    HeaderChip(title: locker, systemImage: "lock.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Spind \(locker)"))
                .accessibilityHint(Text("Spindnummer ändern"))
            }
<<<<<<< HEAD
            if groups > 0 {
                HeaderChip(
                    title: String(localized: "\(done) von \(groups) Sätzen"),
                    systemImage: done == groups ? "checkmark.circle.fill" : "checklist",
                    iconColor: done == groups ? GravityColor.Status.success : nil
                )
=======
            Menu {
                Section {
                    Button(editor.partnerName == nil ? "Trainingspartner hinzufügen" : "Trainingspartner ändern", systemImage: "person.2") {
                        partnerText = editor.partnerName ?? ""
                        isEditingPartner = true
                    }
                    Button(editor.workout.lockerNumber == nil ? "Spindnummer eintragen" : "Spindnummer ändern", systemImage: "lock") {
                        isEditingLocker = true
                    }
                }
                Section {
                    Button("Training beenden…", systemImage: "flag.checkered") { onFinish() }
                }
            } label: {
                CircleIconLabel(systemImage: "ellipsis")
            }
            .accessibilityLabel("Weitere Aktionen")
        }
        .padding(.top, GravitySpacing.xSmall)
    }

    // MARK: Fortschritt und Kennzahlen

    private var stats: some View {
        let totals = editor.workout.totals
        return HStack(spacing: 0) {
            stat("Volumen", value: GravityFormat.volume(totals.volume))
            if let exercise = exerciseProgress {
                divider
                stat("Übung", value: exercise)
            }
            if let heartRate, heartRate.isFresh() {
                divider
                stat("Puls", value: "\(heartRate.beatsPerMinute)", systemImage: "heart.fill", color: GravityColor.Data.cardio)
            }
        }
        .padding(.vertical, GravitySpacing.small)
        .background(GravityColor.surface.opacity(0.7), in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
    }

    /// „2 / 5“: Position der aktuellen Übung.
    private var exerciseProgress: String? {
        let exercises = editor.exercises
        guard !exercises.isEmpty, let current = editor.currentExercise,
              let index = exercises.firstIndex(where: { $0.id == current.id }) else { return nil }
        return "\(index + 1) / \(exercises.count)"
    }

    private var divider: some View {
        Rectangle()
            .fill(GravityColor.hairline)
            .frame(width: 1, height: 32)
    }

    private func stat(_ title: String, value: String, systemImage: String? = nil, color: Color = GravityColor.textSecondary) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(color)
                }
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(GravityColor.textSecondary)
            }
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(GravityColor.textPrimary)
>>>>>>> origin/main
                .contentTransition(.numericText())
                .animation(.snappy, value: done)
            }
            if let volume, volume > 0 {
                HeaderChip(title: GravityFormat.volume(volume), systemImage: "scalemass")
            }
        }
        .fixedSize()
    }
}

/// Ruhige Kapsel im Kopf des Trainings, z. B. Spind oder Satz-Fortschritt.
private struct HeaderChip: View {
    let title: String
    let systemImage: String
    var iconColor: Color?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(iconColor ?? GravityColor.textSecondary)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(GravityColor.textPrimary)
                .monospacedDigit()
        }
        .font(.subheadline.weight(.semibold))
        .lineLimit(1)
        .padding(.horizontal, GravitySpacing.small)
        .frame(height: 36)
        .background(GravityColor.surfaceElevated, in: .capsule)
    }
}

/// Runder Knopf mit Symbol, z. B. Minimieren oder „…“ in der Kopfleiste.
struct CircleIconButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let action: @MainActor () -> Void

    init(_ title: LocalizedStringKey, systemImage: String, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            CircleIconLabel(systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }
}

/// Aussehen der runden Knöpfe, auch als Label eines `Menu`.
struct CircleIconLabel: View {
    let systemImage: String
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .foregroundStyle(GravityColor.textPrimary)
            .frame(width: size, height: size)
            .background(GravityColor.surfaceElevated, in: .circle)
            .contentShape(.circle)
    }
}
<<<<<<< HEAD
=======

/// Satz-Fortschritt mit Beschriftung über dem Balken. Der Balken beginnt mit einem Punkt in der
/// Kraft-Farbe, damit er auch bei 0 % als Fortschritt und nicht als Trennlinie gelesen wird.
/// Bewusst nicht in der Akzentfarbe: die gehört dem Abhak-Knopf in der Satzleiste.
struct WorkoutProgress: View {
    let done: Int
    let total: Int

    private var fraction: Double {
        total > 0 ? Double(done) / Double(total) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            HStack(alignment: .firstTextBaseline) {
                Text("Sätze")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(GravityColor.textSecondary)
                Spacer()
                Text("\(done) von \(total)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(GravityColor.textPrimary)
                    .contentTransition(.numericText())
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(GravityColor.surfaceElevated)
                    Capsule()
                        .fill(done == total ? GravityColor.Status.success : GravityColor.Data.strength)
                        .frame(width: max(proxy.size.height, proxy.size.width * fraction))
                }
            }
            .frame(height: 8)
        }
        .animation(.snappy, value: done)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fortschritt")
        .accessibilityValue(Text("\(done) von \(GravityFormat.count(total, "Satz", "Sätzen")) erledigt"))
    }
}
>>>>>>> origin/main
