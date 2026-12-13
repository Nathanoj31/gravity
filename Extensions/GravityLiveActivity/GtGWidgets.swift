import LiveActivityService
import SwiftUI
import WidgetKit

// GtG-Widgets (Grease the Groove) mit „+1 Satz“ direkt auf dem Homescreen. Jonathan wollte alle vier Entwürfe
// selbst in der Widget-Galerie aussuchen: Zähler (D), Ring (A), Satz-Punkte (B) und Tageslinie (C), je klein
// und mittel. Der Knopf läuft über `LogGtGSetIntent` in der App; den Stand schreibt die App in die App Group.

/// Variante D „Großer Zähler“: große Zahl 3/5, Balken je Satz, −1 und +1.
struct GtGCounterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GtGSharedStore.widgetKinds[0], provider: GtGProvider()) { entry in
            GtGWidgetContainer(entry: entry) { GtGCounterView(state: $0) }
        }
        .configurationDisplayName("GtG Zähler")
        .description("GtG-Sätze von heute mit +1 und −1.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Variante A „Ring“: Fortschrittsring, +1 in der Mitte.
struct GtGRingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GtGSharedStore.widgetKinds[1], provider: GtGProvider()) { entry in
            GtGWidgetContainer(entry: entry) { GtGRingView(state: $0) }
        }
        .configurationDisplayName("GtG Ring")
        .description("Fortschrittsring mit +1 in der Mitte.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Variante B „Satz-Punkte“: ein Punkt je Satz, mittel mit Uhrzeit.
struct GtGDotsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GtGSharedStore.widgetKinds[2], provider: GtGProvider()) { entry in
            GtGWidgetContainer(entry: entry) { GtGDotsView(state: $0) }
        }
        .configurationDisplayName("GtG Punkte")
        .description("Ein Punkt je Satz, mit Uhrzeit.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Variante C „Tageslinie“: die geplanten GtG-Zeiten als Strecke über den Tag.
struct GtGTimelineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: GtGSharedStore.widgetKinds[3], provider: GtGProvider()) { entry in
            GtGWidgetContainer(entry: entry) { GtGTimelineView(state: $0) }
        }
        .configurationDisplayName("GtG Tageslinie")
        .description("Deine GtG-Zeiten über den Tag und der nächste Satz.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Daten

struct GtGEntry: TimelineEntry {
    let date: Date
    /// `nil`, wenn die App noch nichts geschrieben hat oder die App Group fehlt.
    let state: GtGDayState?
}

struct GtGProvider: TimelineProvider {
    func placeholder(in context: Context) -> GtGEntry {
        GtGEntry(date: .now, state: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (GtGEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        completion(GtGEntry(date: .now, state: GtGSharedStore().displayState()))
    }

    /// Jetzt und um Mitternacht (dann beginnt der Zähler bei 0). Neu geladen wird nach jedem Tipp von der App.
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<GtGEntry>) -> Void) {
        let store = GtGSharedStore()
        let now = Date.now
        var entries = [GtGEntry(date: now, state: store.displayState(at: now))]
        if let midnight = Calendar.current.dateInterval(of: .day, for: now)?.end {
            entries.append(GtGEntry(date: midnight, state: store.load()?.current(at: midnight)))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Bausteine

enum GtGWidgetColor {
    /// `GravityColor.Data.strength`
    static let progress = WidgetColor.strength
    static let track = WidgetColor.surface

    static func tint(_ state: GtGDayState) -> Color {
        state.isComplete ? WidgetColor.success : progress
    }
}

/// Hintergrund, Link in die App und Hinweis, wenn GtG aus ist oder die App noch nichts geschrieben hat.
struct GtGWidgetContainer<Content: View>: View {
    let entry: GtGEntry
    @ViewBuilder let content: (GtGDayState) -> Content

    var body: some View {
        Group {
            if let state = entry.state, state.isEnabled {
                content(state)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("GtG")
                        .font(.widget(.caption, weight: .semibold))
                        .foregroundStyle(WidgetColor.secondary)
                    Spacer(minLength: 0)
                    Text(entry.state == nil ? "Öffne Gravity einmal, dann zählst du hier." : "GtG ist in den Einstellungen aus.")
                        .font(.widget(.footnote, weight: .medium))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .gravityWidgetBackground()
        .widgetURL(URL(string: "gravity://home"))
    }
}

/// Rote „+1“-Taste; nach dem Tagesziel grau, weil die Hauptsache erledigt ist.
struct GtGPlusButton: View {
    let state: GtGDayState
    var title: String = "+1"
    var height: CGFloat = 38
    var isCircle = false

    var body: some View {
        Button(intent: LogGtGSetIntent()) {
            Text(title)
                .font(.widget(.subheadline, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: isCircle ? height : .infinity)
                .frame(width: isCircle ? height : nil, height: height)
                .widgetButtonBackground(isProminent: !state.isComplete, in: .capsule)
        }
        .buttonStyle(.plain)
    }
}

/// Kontur-„−“-Taste zum Zurücknehmen des letzten Satzes.
struct GtGMinusButton: View {
    var size: CGFloat = 38

    var body: some View {
        Button(intent: UndoGtGSetIntent()) {
            Image(systemName: "minus")
                .font(.widget(.subheadline, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .widgetButtonBackground(isProminent: false, in: .circle)
        }
        .buttonStyle(.plain)
    }
}

/// „3/5“ mit grauem Nenner.
struct GtGCountText: View {
    let state: GtGDayState
    var size: CGFloat = 44

    var body: some View {
        let done = Text("\(state.done)").foregroundStyle(state.isComplete ? WidgetColor.success : .white)
        let target = Text("/\(state.target)").font(.widget(size: size * 0.6, weight: .semibold)).foregroundStyle(WidgetColor.tertiary)
        Text("\(done)\(target)")
            .font(.widget(size: size, weight: .bold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// Ein Balkenstück je Satz.
struct GtGSegments: View {
    let state: GtGDayState
    var height: CGFloat = 6

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<state.target, id: \.self) { index in
                Capsule()
                    .fill(index < state.done ? GtGWidgetColor.tint(state) : GtGWidgetColor.track)
                    .frame(height: height)
            }
        }
    }
}

/// Ein Punkt je Satz; der nächste gestrichelt.
struct GtGDots: View {
    let state: GtGDayState
    var size: CGFloat = 18
    var spacing: CGFloat = 7
    var showsTimes = false

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            ForEach(0..<state.target, id: \.self) { index in
                VStack(spacing: 4) {
                    dot(index)
                    if showsTimes {
                        Text(index < state.done ? state.setTimes[index].formatted(.dateTime.hour().minute()) : "–")
                            .font(.widget(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(WidgetColor.tertiary)
                            .fixedSize()
                    }
                }
            }
        }
    }

    @ViewBuilder private func dot(_ index: Int) -> some View {
        if index < state.done {
            Circle().fill(GtGWidgetColor.tint(state)).frame(width: size, height: size)
        } else {
            Circle()
                .strokeBorder(
                    .white.opacity(0.25),
                    style: StrokeStyle(lineWidth: 2, dash: index == state.done ? [3, 3] : [])
                )
                .frame(width: size, height: size)
        }
    }
}

/// Fortschrittsring.
struct GtGRing<Center: View>: View {
    let state: GtGDayState
    var lineWidth: CGFloat = 11
    @ViewBuilder let center: () -> Center

    var body: some View {
        ZStack {
            Circle().stroke(GtGWidgetColor.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: state.fraction)
                .stroke(GtGWidgetColor.tint(state), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center()
        }
        .padding(lineWidth / 2)
    }
}

/// Strecke von 8 bis 22 Uhr mit den geplanten GtG-Zeiten; erledigte Zeiten gefüllt, „jetzt“ als Strich.
struct GtGDayLine: View {
    let state: GtGDayState
    let now: Date
    var dotSize: CGFloat = 12

    private let firstHour = 8.0
    private let lastHour = 22.0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .topLeading) {
                Capsule().fill(GtGWidgetColor.track).frame(height: 5).offset(y: (dotSize - 5) / 2)
                Capsule()
                    .fill(GtGWidgetColor.progress.opacity(0.35))
                    .frame(width: width * position(now), height: 5)
                    .offset(y: (dotSize - 5) / 2)
                ForEach(Array(state.plannedTimes.enumerated()), id: \.offset) { index, time in
                    let isDone = index < state.done
                    VStack(spacing: 3) {
                        Circle()
                            .fill(isDone ? GtGWidgetColor.tint(state) : WidgetColor.background)
                            .overlay(Circle().strokeBorder(isDone ? GtGWidgetColor.tint(state) : .white.opacity(0.5), lineWidth: 2))
                            .frame(width: dotSize, height: dotSize)
                        Text(time.formatted(.dateTime.hour().minute()))
                            .font(.widget(size: 10, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(isDone ? WidgetColor.secondary : .white)
                            .fixedSize()
                    }
                    .frame(width: 40)
                    .offset(x: width * position(time) - 20)
                }
                Capsule()
                    .fill(.white)
                    .frame(width: 2, height: dotSize + 4)
                    .offset(x: width * position(now) - 1, y: -2)
            }
        }
        .frame(height: dotSize + 16)
    }

    private func position(_ date: Date) -> CGFloat {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = Double(components.hour ?? 0) + Double(components.minute ?? 0) / 60
        return CGFloat(min(max((hour - firstHour) / (lastHour - firstHour), 0), 1))
    }
}

// MARK: - D Zähler

struct GtGCounterView: View {
    let state: GtGDayState
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemMedium {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("GtG · \(state.exerciseName)")
                            .font(.widget(.caption, weight: .semibold))
                            .foregroundStyle(WidgetColor.secondary)
                            .lineLimit(1)
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            GtGCountText(state: state, size: 40)
                            Text("Sätze").font(.widget(.subheadline, weight: .semibold)).foregroundStyle(WidgetColor.secondary)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(state.totalReps)").font(.widget(.title3, weight: .bold)).monospacedDigit().foregroundStyle(.white)
                        Text("von \(state.targetReps) Wdh.").font(.widget(.caption2)).foregroundStyle(WidgetColor.tertiary)
                    }
                }
                GtGSegments(state: state, height: 7)
                HStack(spacing: 8) {
                    if state.done > 0 { GtGMinusButton() }
                    GtGPlusButton(state: state, title: "+1 Satz · \(state.repsPerSet) Wdh.")
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(state.exerciseName) · \(state.repsPerSet) Wdh.")
                    .font(.widget(.caption, weight: .semibold))
                    .foregroundStyle(WidgetColor.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                GtGCountText(state: state, size: 46)
                GtGSegments(state: state)
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    if state.done > 0 { GtGMinusButton() }
                    GtGPlusButton(state: state)
                }
            }
        }
    }
}

// MARK: - A Ring

struct GtGRingView: View {
    let state: GtGDayState
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemMedium {
            HStack(spacing: 16) {
                GtGRing(state: state, lineWidth: 12) {
                    VStack(spacing: 0) {
                        GtGCountText(state: state, size: 28)
                        Text("Sätze").font(.widget(.caption2)).foregroundStyle(WidgetColor.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(state.exerciseName).font(.widget(.headline)).foregroundStyle(.white).lineLimit(1)
                    Text("\(state.repsPerSet) Wdh. je Satz · \(state.totalReps) von \(state.targetReps)")
                        .font(.widget(.caption)).foregroundStyle(WidgetColor.secondary).lineLimit(1)
                    if let last = state.setTimes.last {
                        Text("Zuletzt \(last.formatted(.dateTime.hour().minute()))")
                            .font(.widget(.caption)).foregroundStyle(WidgetColor.tertiary)
                    }
                    Spacer(minLength: 0)
                    GtGPlusButton(state: state, title: "+1 Satz")
                }
            }
        } else {
            VStack(spacing: 6) {
                Text("GtG · \(state.exerciseName)")
                    .font(.widget(.caption, weight: .semibold))
                    .foregroundStyle(WidgetColor.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                GtGRing(state: state, lineWidth: 10) {
                    GtGPlusButton(state: state, height: 54, isCircle: true)
                }
                Text("\(state.done) / \(state.target) Sätze · \(state.repsPerSet) Wdh.")
                    .font(.widget(.caption2))
                    .monospacedDigit()
                    .foregroundStyle(WidgetColor.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - B Punkte

struct GtGDotsView: View {
    let state: GtGDayState
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemMedium {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("GtG heute").font(.widget(.caption, weight: .semibold)).foregroundStyle(WidgetColor.secondary)
                        Text("\(state.exerciseName) · \(state.repsPerSet) Wdh.").font(.widget(.headline)).foregroundStyle(.white).lineLimit(1)
                    }
                    Spacer()
                    GtGCountText(state: state, size: 22)
                }
                GtGDots(state: state, size: 24, spacing: 18, showsTimes: true)
                Spacer(minLength: 0)
                GtGPlusButton(state: state, title: "+1 Satz")
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("GtG heute").font(.widget(.caption, weight: .semibold)).foregroundStyle(WidgetColor.secondary)
                Text(state.exerciseName).font(.widget(.headline)).foregroundStyle(.white).lineLimit(1)
                Text("\(state.repsPerSet) Wdh.").font(.widget(.caption)).foregroundStyle(WidgetColor.secondary)
                Spacer(minLength: 0)
                GtGDots(state: state, size: state.target > 6 ? 12 : 17, spacing: state.target > 6 ? 4 : 7)
                Spacer(minLength: 0)
                GtGPlusButton(state: state, title: "+1 Satz")
            }
        }
    }
}

// MARK: - C Tageslinie

struct GtGTimelineView: View {
    let state: GtGDayState
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .systemMedium {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("GtG · \(state.exerciseName) × \(state.repsPerSet)")
                            .font(.widget(.caption, weight: .semibold)).foregroundStyle(WidgetColor.secondary).lineLimit(1)
                        Text("\(state.done) von \(GtGFormat.sets(state.target))")
                            .font(.widget(.headline)).monospacedDigit().foregroundStyle(.white)
                    }
                    Spacer()
                    GtGPlusButton(state: state, height: 44, isCircle: true)
                }
                Spacer(minLength: 0)
                GtGDayLine(state: state, now: .now)
                Text(footer).font(.widget(.caption2)).foregroundStyle(WidgetColor.tertiary).lineLimit(1)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("GtG").font(.widget(.caption, weight: .semibold)).foregroundStyle(WidgetColor.secondary)
                    Spacer()
                    Text("\(state.done)/\(state.target)").font(.widget(.subheadline, weight: .bold)).monospacedDigit().foregroundStyle(.white)
                }
                Text(state.exerciseName).font(.widget(.headline)).foregroundStyle(.white).lineLimit(1)
                Text(nextText).font(.widget(.caption)).foregroundStyle(WidgetColor.secondary).lineLimit(1)
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    GtGDots(state: state, size: 10, spacing: 4)
                    Spacer(minLength: 4)
                    GtGPlusButton(state: state, height: 46, isCircle: true)
                }
            }
        }
    }

    private var nextText: String {
        if state.isComplete { return String(localized: "Tagesziel geschafft") }
        guard let next = state.nextPlannedTime() else { return String(localized: "Noch \(state.target - state.done) offen") }
        return String(localized: "Nächster Satz \(next.formatted(.dateTime.hour().minute()))")
    }

    private var footer: String {
        guard let last = state.setTimes.last else { return nextText }
        return "\(nextText) · " + String(localized: "zuletzt \(last.formatted(.dateTime.hour().minute()))")
    }
}

enum GtGFormat {
    /// „1 Satz“ / „5 Sätzen“ (Dativ nach „von“).
    static func sets(_ count: Int) -> String {
        count == 1 ? String(localized: "1 Satz") : String(localized: "\(count) Sätzen")
    }
}
