import DesignSystem
import Domain
import Persistence
import SwiftUI

/// Womit ein nachgetragenes Training startet: ein Plan-Tag oder ein früheres Training mit seinen Übungen.
public struct PastWorkoutSource: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case planDay(UUID)
        case repeatWorkout(UUID)
    }

    public let kind: Kind
    /// z. B. „Push“ bzw. „Pull · 5. Dez.“.
    public let title: String

    public var id: Kind { kind }

    public init(kind: Kind, title: String) {
        self.kind = kind
        self.title = title
    }
}

/// Neues vergangenes Training anlegen (WO-21). Danach öffnet sich der Editor für Übungen und Sätze.
///
/// Variante 22A (09.12.2026): Tag, Dauer und Vorlage per Antippen; Datum und Uhrzeit lassen sich
/// darunter direkt frei eingeben.
///
/// Mit „Übungen“ übernimmt es Übungen und Sätze eines Plan-Tags oder früheren Trainings, dann bleibt im Editor
/// nur noch das Abhaken (leere Felder füllt das letzte Mal).
public struct AddPastWorkoutView: View {
    private let repository: any WorkoutRepository
    private let sources: [PastWorkoutSource]
    private let onCreated: @MainActor (Workout, PastWorkoutSource.Kind?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var start = AddPastWorkoutView.defaultStart()
    @State private var showsCustomDuration = false
    @State private var durationMinutes = 60
    @State private var errorMessage: String?
    @State private var source: PastWorkoutSource.Kind?

    /// - Parameter sources: Vorlagen zur Auswahl, die wahrscheinlichste zuerst (sie ist vorausgewählt).
    public init(
        repository: any WorkoutRepository,
        sources: [PastWorkoutSource] = [],
        onCreated: @escaping @MainActor (Workout, PastWorkoutSource.Kind?) -> Void
    ) {
        self.repository = repository
        self.sources = sources
        self.onCreated = onCreated
        _source = State(initialValue: sources.first?.kind)
    }

    private static let durations = [45, 60, 75, 90]

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GravitySpacing.large) {
                    whenSection
                    durationSection
                    if !sources.isEmpty {
                        sourceSection
                    }
                }
                .padding(.horizontal, GravitySpacing.screenHorizontal)
                .padding(.vertical, GravitySpacing.medium)
            }
            .scrollIndicators(.hidden)
            .background(GravityColor.background)
            .navigationTitle("Training nachtragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                CloseToolbarItem("Abbrechen") { dismiss() }
                ConfirmToolbarItem("Weiter", systemImage: nil, action: create)
            }
            .errorAlert($errorMessage)
        }
        .gravityFormSheet()
    }

    // MARK: Wann

    private var whenSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            caption("Wann?")
            FlowLayout(spacing: GravitySpacing.xSmall) {
                ForEach(quickDays, id: \.self) { day in
                    PastChip(title: dayTitle(day), isSelected: calendar.isDate(start, inSameDayAs: day)) {
                        setDay(day)
                    }
                }
            }
            // Eigene Eingabe direkt sichtbar, für jeden Tag und jede Uhrzeit.
            DatePicker("Datum und Uhrzeit", selection: $start, in: ...Date.now)
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.textPrimary)
                .padding(.horizontal, GravitySpacing.medium)
                .padding(.vertical, GravitySpacing.xSmall)
                .panelSurface()
        }
    }

    private var calendar: Calendar { .current }

    /// Gestern und die beiden Tage davor.
    private var quickDays: [Date] {
        let today = calendar.startOfDay(for: .now)
        return (1...3).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    private func dayTitle(_ day: Date) -> String {
        let today = calendar.startOfDay(for: .now)
        if calendar.date(byAdding: .day, value: -1, to: today) == day { return String(localized: "Gestern") }
        return day.formatted(.dateTime.weekday(.abbreviated).day().locale(GravityFormat.locale))
    }

    /// Setzt den Tag und behält die gewählte Uhrzeit.
    private func setDay(_ day: Date) {
        let time = calendar.dateComponents([.hour, .minute], from: start)
        start = calendar.date(bySettingHour: time.hour ?? 18, minute: time.minute ?? 0, second: 0, of: day) ?? day
    }

    /// Gestern um 18 Uhr: die häufigste Trainingszeit, wenn nichts anderes bekannt ist.
    private static func defaultStart() -> Date {
        let calendar = Calendar.current
        let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: .now)) ?? .now
        return calendar.date(bySettingHour: 18, minute: 0, second: 0, of: yesterday) ?? yesterday
    }

    // MARK: Dauer

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            caption("Wie lange?")
            FlowLayout(spacing: GravitySpacing.xSmall) {
                ForEach(Self.durations, id: \.self) { minutes in
                    PastChip(title: String(localized: "\(minutes) min"), isSelected: !showsCustomDuration && durationMinutes == minutes) {
                        showsCustomDuration = false
                        durationMinutes = minutes
                    }
                }
                PastChip(title: String(localized: "Andere"), isSelected: showsCustomDuration || !Self.durations.contains(durationMinutes)) {
                    withAnimation(.snappy) { showsCustomDuration = true }
                }
            }
            if showsCustomDuration {
                Stepper(value: $durationMinutes, in: 5...600, step: 5) {
                    Text(GravityFormat.duration(TimeInterval(durationMinutes * 60)))
                        .font(.gravity(.subheadline, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textPrimary)
                }
                .padding(.horizontal, GravitySpacing.medium)
                .padding(.vertical, GravitySpacing.xSmall)
                .panelSurface()
            }
        }
    }

    // MARK: Was

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            caption("Was?")
            ForEach(sources) { item in
                sourceCard(title: item.title, isSelected: source == item.kind) { source = item.kind }
            }
            sourceCard(title: String(localized: "Leer"), isSelected: source == nil, isMuted: true) { source = nil }
        }
    }

    private func sourceCard(title: String, isSelected: Bool, isMuted: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(isMuted ? GravityColor.textSecondary : GravityColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: GravitySpacing.xSmall)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.gravity(.footnote, weight: .bold))
                        .foregroundStyle(GravityColor.textPrimary)
                }
            }
            .padding(.horizontal, GravitySpacing.medium)
            .frame(minHeight: 48)
            .panelSurface()
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: GravityRadius.tile, style: .continuous)
                        .strokeBorder(GravityColor.textPrimary, lineWidth: 1.5)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func caption(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.gravity(.subheadline, weight: .semibold))
            .foregroundStyle(GravityColor.textSecondary)
    }

    private func create() {
        do {
            let workout = try repository.createPastWorkout(start: start, end: start.addingTimeInterval(TimeInterval(durationMinutes * 60)))
            dismiss()
            onCreated(workout, source)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Kapsel zum Antippen: gewählt weiß gefüllt, sonst grau.
private struct PastChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.gravity(.subheadline, weight: .semibold))
                .foregroundStyle(isSelected ? GravityColor.background : GravityColor.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, GravitySpacing.small)
                .frame(minHeight: 36)
                .background(isSelected ? GravityColor.textPrimary : GravityColor.surfaceElevated, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
