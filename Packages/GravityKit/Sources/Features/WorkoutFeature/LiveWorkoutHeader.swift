import DesignSystem
import Domain
import MusicService
import Persistence
import SwiftUI
import WorkoutSession

/// Kopf des Live-Workouts im Bevel-Stil: links groß die Dauer und darunter der Trainingsname,
/// rechts Minimieren und „…“. Unter dem Namen der Spind als Text, darunter
/// der Satz-Fortschritt als Textzeile mit einem Strich je Satz (keine Kapseln).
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
    @State private var isShowingIntervalTimer = false

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.medium) {
            HStack(alignment: .top, spacing: GravitySpacing.xSmall) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(editor.workout.startedAt, style: .timer)
                        .font(.gravity(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    subtitleRow
                }
                Spacer(minLength: GravitySpacing.xSmall)
                CircleIconButton("Minimieren", systemImage: "chevron.down", action: onMinimize)
                actionsMenu
            }
            metrics
        }
        .padding(.top, GravitySpacing.xSmall)
        .sheet(isPresented: $isEditingLocker) {
            LockerEditSheet(editor: editor)
        }
        .fullScreenCover(isPresented: $isShowingIntervalTimer) {
            IntervalTimerView { summary in editor.logInterval(summary) }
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

    /// „Beine · Spind 50“: Der Spind steht als ruhiger Text hinter dem Trainingsnamen, ein Tipp ändert ihn.
    private var subtitleRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(subtitle)
                .lineLimit(2)
            if let locker = editor.workout.lockerNumber {
                Button {
                    isEditingLocker = true
                } label: {
                    HStack(spacing: 0) {
                        Text(verbatim: " · ")
                        Text("Spind \(locker)")
                    }
                }
                .buttonStyle(.plain)
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel(Text("Spind \(locker)"))
                .accessibilityHint(Text("Spindnummer ändern"))
            }
        }
        .font(.gravity(.headline))
        .foregroundStyle(GravityColor.textSecondary)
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
                WornLoadMenuItems(editor: editor)
                Button("EMOM/AMRAP-Timer", systemImage: "timer") { isShowingIntervalTimer = true }
            }
            Section {
                Button("Training beenden…", systemImage: "flag.checkered") { onFinish() }
            }
        } label: {
            CircleIconLabel(systemImage: "ellipsis")
        }
        .accessibilityLabel("Weitere Aktionen")
    }

    // MARK: Fortschritt

    /// Satz-Fortschritt als Textzeile („4 von 5 Sätzen“, rechts das Volumen) und darunter je Satz ein Strich,
    /// erledigte grün. Keine Kapseln: offen und ruhig, damit der Kopf nicht mit der Satzliste konkurriert.
    @ViewBuilder private var metrics: some View {
        let groups = editor.exercises.flatMap(\.setGroups)
        let done = groups.count(where: \.isCompleted)
        let volume = editor.workout.totals.volume
        if !groups.isEmpty || editor.wornLoad != nil {
            VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
                HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
                    if !groups.isEmpty {
                        Text("\(done) von \(GravityFormat.count(groups.count, String(localized: "Satz"), String(localized: "Sätzen")))")
                            .foregroundStyle(done == groups.count ? GravityColor.Status.success : GravityColor.textSecondary)
                            .contentTransition(.numericText())
                            .animation(.snappy, value: done)
                    }
                    if let load = editor.wornLoad {
                        // Angelegte Weste/Gürtel bleibt sichtbar, ein Tipp legt sie ab (CA-06).
                        Menu {
                            Button("\(WornLoadText.title(load)) ablegen", systemImage: "minus.circle") { editor.putOn(nil) }
                        } label: {
                            Label(WornLoadText.title(load), systemImage: WornLoadText.icon(load.kind))
                                .foregroundStyle(GravityColor.textSecondary)
                        }
                        .accessibilityLabel(Text("\(WornLoadText.title(load)) angelegt"))
                    }
                    Spacer(minLength: 0)
                    if volume > 0 {
                        Text(GravityFormat.volume(volume))
                            .foregroundStyle(GravityColor.textSecondary)
                            .accessibilityLabel(Text("Volumen \(GravityFormat.volume(volume))"))
                    }
                }
                .font(.gravity(.subheadline, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                if !groups.isEmpty {
                    SetProgressStrokes(total: groups.count, done: done)
                }
            }
        }
    }
}

/// Je Satz ein kurzer Strich, erledigte grün. Bei sehr vielen Sätzen ein durchgehender Balken,
/// damit die Striche nicht zu Punkten schrumpfen.
struct SetProgressStrokes: View {
    private static let maxStrokes = 24

    let total: Int
    let done: Int

    var body: some View {
        Group {
            if total <= Self.maxStrokes {
                HStack(spacing: 4) {
                    ForEach(0..<total, id: \.self) { index in
                        Capsule()
                            .fill(index < done ? GravityColor.Status.success : GravityColor.surfaceElevated)
                    }
                }
            } else {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(GravityColor.surfaceElevated)
                        Capsule()
                            .fill(GravityColor.Status.success)
                            .frame(width: proxy.size.width * CGFloat(done) / CGFloat(max(total, 1)))
                    }
                }
            }
        }
        .frame(height: 4)
        .animation(.snappy, value: done)
        .accessibilityHidden(true)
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
            .font(.gravity(.body, weight: .semibold))
            .foregroundStyle(GravityColor.textPrimary)
            .frame(width: size, height: size)
            .outlineBackground(.circle)
            .contentShape(.circle)
    }
}

/// Kleine Kopfleiste, sobald der große Kopf weggescrollt ist (Mischung B, 14.12.2026): links die Dauer und
/// darunter grün „5 von 12 Sätzen“, rechts die Musik mit Songtitel, unten je Satz ein Strich.
/// So bleiben Zeit, Fortschritt und Spotify auch unten bei den Übungen sichtbar.
struct CompactWorkoutBar: View {
    let editor: WorkoutEditor
    let music: (any MusicControlling)?

    var body: some View {
        let groups = editor.exercises.flatMap(\.setGroups)
        let done = groups.count(where: \.isCompleted)
        VStack(spacing: GravitySpacing.xSmall) {
            HStack(spacing: GravitySpacing.small) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(editor.workout.startedAt, style: .timer)
                        .font(.gravity(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                    if !groups.isEmpty {
                        Text("\(done) von \(GravityFormat.count(groups.count, String(localized: "Satz"), String(localized: "Sätzen")))")
                            .font(.gravity(.caption, weight: .semibold).monospacedDigit())
                            .foregroundStyle(GravityColor.Status.success)
                            .contentTransition(.numericText())
                            .animation(.snappy, value: done)
                    }
                }
                .lineLimit(1)
                Spacer(minLength: GravitySpacing.xSmall)
                if let music {
                    CompactMusicControls(music: music)
                }
            }
            if !groups.isEmpty {
                SetProgressStrokes(total: groups.count, done: done)
            }
        }
        .padding(.horizontal, GravitySpacing.screenHorizontal)
        .padding(.top, GravitySpacing.xxSmall)
        .padding(.bottom, GravitySpacing.xSmall)
        .background {
            GravityColor.background.ignoresSafeArea(edges: .top)
        }
    }
}
