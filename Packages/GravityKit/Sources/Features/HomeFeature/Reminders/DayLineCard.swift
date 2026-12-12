import DesignSystem
import Domain
import NotificationService
import SwiftUI

/// Karte „Dein Tag“ auf Home (Variante 4E vom 10.12.2026): der Tag als Linie bis Mitternacht,
/// jede Erinnerung als Punkt an ihrer Uhrzeit, der Strich zeigt jetzt. Punkte antippen hakt ab
/// (Creatin, Handy weg) bzw. startet die Sache. Ein erledigter GtG-Punkt nimmt beim Antippen den Satz zurück,
/// wie das Abhaken bei den anderen umschaltbar. Darunter immer nur das Nächste mit einem Knopf.
struct DayLineCard: View {
    let reminders: ReminderCenter
    let canStart: @MainActor (ReminderKind) -> Bool
    let onStart: @MainActor (ReminderKind) -> Void
    /// Erledigten GtG-Punkt erneut angetippt: letzten GtG-Satz zurücknehmen.
    let onUndoGtG: @MainActor () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let items = reminders.todayItems()
            if !items.isEmpty {
                content(items, now: timeline.date)
            }
        }
    }

    private func content(_ items: [ReminderDayItem], now: Date) -> some View {
        let open = items.filter { !$0.isDone }
        return VStack(alignment: .leading, spacing: GravitySpacing.small) {
            HStack(alignment: .firstTextBaseline) {
                Text("Dein Tag")
                    .font(.gravity(.headline))
                    .foregroundStyle(GravityColor.textPrimary)
                Spacer()
                Text(open.isEmpty ? String(localized: "Alles erledigt") : String(localized: "noch \(open.count) offen"))
                    .font(.gravity(.footnote))
                    .foregroundStyle(open.isEmpty ? GravityColor.Status.success : GravityColor.textSecondary)
            }
            DayLine(items: items, now: now, onTap: tap)
            if let next = Self.next(in: open, now: now) {
                Divider().overlay(GravityColor.hairline)
                nextRow(next)
            }
        }
        .padding(GravitySpacing.medium)
        .panelSurface()
        .gravityHaptic(.setCompleted, trigger: items.filter(\.isDone).count)
    }

    /// Überfällig vor Kommendem: was schon hätte passieren sollen, steht zuerst.
    static func next(in open: [ReminderDayItem], now: Date) -> ReminderDayItem? {
        open.first { $0.time <= now } ?? open.first
    }

    private func nextRow(_ item: ReminderDayItem) -> some View {
        HStack(spacing: GravitySpacing.small) {
            PanelIcon(systemImage: item.kind.symbolName, tint: item.kind.tint)
                .panelIconStyle(.filled)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "Als Nächstes: \(item.kind.title)"))
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                Text([item.time.formatted(date: .omitted, time: .shortened), item.detail].compactMap(\.self).joined(separator: " · "))
                    .font(.gravity(.caption))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: GravitySpacing.xSmall)
            if let title = buttonTitle(for: item.kind) {
                Button(title) { tap(item) }
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .padding(.horizontal, GravitySpacing.small)
                    .frame(minHeight: 34)
                    .background(GravityColor.surfaceElevated, in: .capsule)
                    .buttonStyle(.plain)
            }
        }
    }

    private func buttonTitle(for kind: ReminderKind) -> String? {
        if kind.isCheckable { return String(localized: "Abhaken") }
        if kind == .gtg { return String(localized: "+1 Satz") }
        return canStart(kind) ? String(localized: "Start") : nil
    }

    private func tap(_ item: ReminderDayItem) {
        if item.kind.isCheckable {
            withAnimation(.snappy) { reminders.toggleCheck(item.kind) }
        } else if item.kind == .gtg, item.isDone {
            withAnimation(.snappy) { onUndoGtG() }
        } else if canStart(item.kind) {
            onStart(item.kind)
        }
    }
}

/// Die Linie selbst: Stunden von morgens bis Mitternacht, Punkte an den Uhrzeiten, Strich = jetzt.
private struct DayLine: View {
    let items: [ReminderDayItem]
    let now: Date
    let onTap: @MainActor (ReminderDayItem) -> Void

    private let calendar = Calendar.current
    private let lineY: CGFloat = 22

    var body: some View {
        let range = hourRange
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(GravityColor.surfaceElevated)
                    .frame(width: width, height: 4)
                    .offset(y: lineY - 2)
                Capsule()
                    .fill(GravityColor.textPrimary.opacity(0.35))
                    .frame(width: width * fraction(of: now, in: range), height: 4)
                    .offset(y: lineY - 2)
                Rectangle()
                    .fill(GravityColor.textPrimary)
                    .frame(width: 2, height: 26)
                    .offset(x: width * fraction(of: now, in: range) - 1, y: lineY - 13)
                ForEach(items) { item in
                    point(item)
                        .position(x: width * fraction(of: item.time, in: range), y: lineY)
                }
                ForEach(labels(in: range), id: \.self) { hour in
                    Text("\(hour % 24)")
                        .font(.gravity(.caption2))
                        .monospacedDigit()
                        .foregroundStyle(GravityColor.textTertiary)
                        .fixedSize()
                        .position(x: width * CGFloat(hour - range.lowerBound) / CGFloat(range.count - 1), y: lineY + 30)
                }
            }
        }
        .frame(height: lineY + 40)
        .padding(.horizontal, 16)
    }

    private func point(_ item: ReminderDayItem) -> some View {
        let size: CGFloat = item.kind == .gtg ? 24 : 32
        return Button { onTap(item) } label: {
            ZStack {
                Circle()
                    .fill(item.isDone ? item.kind.tint : GravityColor.surface)
                Circle()
                    .strokeBorder(item.isDone ? .clear : item.kind.tint, lineWidth: 2)
                Image(systemName: item.isDone ? "checkmark" : item.kind.symbolName)
                    .font(.gravity(size: size * 0.42, weight: .bold))
                    .foregroundStyle(item.isDone ? GravityColor.background : item.kind.tint)
            }
            .frame(width: size, height: size)
            .frame(width: 44, height: 44)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(item.kind.title), \(item.time.formatted(date: .omitted, time: .shortened))"))
        .accessibilityValue(Text(item.isDone ? String(localized: "erledigt") : String(localized: "offen")))
    }

    /// Von der vollen Stunde des ersten Termins (spätestens 8 Uhr) bis Mitternacht.
    private var hourRange: ClosedRange<Int> {
        let first = items.map { calendar.component(.hour, from: $0.time) }.min() ?? 8
        return min(first, 8)...24
    }

    private func fraction(of date: Date, in range: ClosedRange<Int>) -> CGFloat {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
        let span = Double(range.upperBound - range.lowerBound)
        return CGFloat(min(max((hours - Double(range.lowerBound)) / span, 0), 1))
    }

    /// Beschriftung alle 4 Stunden.
    private func labels(in range: ClosedRange<Int>) -> [Int] {
        stride(from: range.upperBound, through: range.lowerBound, by: -4).reversed()
    }
}
