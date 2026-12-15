import SwiftUI

/// Eine Wahlmöglichkeit in `TitleMenu`, z. B. ein Plan-Tag mit „gestern“ als Zusatz.
public struct TitleMenuOption: Identifiable {
    public let id: UUID
    public let title: String
    public let detail: String?
    public let isSelected: Bool

    public init(id: UUID, title: String, detail: String? = nil, isSelected: Bool) {
        self.id = id
        self.title = title
        self.detail = detail
        self.isSelected = isSelected
    }

    /// Variante mit „zuletzt“-Angabe als Zusatz („gestern“, „vor 3 Tagen“, „noch nie“).
    public init(id: UUID, title: String, lastDone: Date?, isSelected: Bool, now: Date = .now) {
        self.init(id: id, title: title, detail: GravityFormat.lastDone(lastDone, now: now), isSelected: isSelected)
    }
}

/// Titel, der zugleich eine Auswahl ist: „Pull ⌄“ öffnet ein iOS-Menü mit allen Möglichkeiten (Variante A, 15.12.2026).
/// Kein zusätzliches Element auf dem Screen; mit nur einer Möglichkeit bleibt es ein schlichter Titel.
public struct TitleMenu: View {
    private let title: String
    private let font: Font
    private let options: [TitleMenuOption]
    private let onSelect: @MainActor (UUID) -> Void

    public init(_ title: String, font: Font, options: [TitleMenuOption], onSelect: @escaping @MainActor (UUID) -> Void) {
        self.title = title
        self.font = font
        self.options = options
        self.onSelect = onSelect
    }

    public var body: some View {
        if options.count < 2 {
            label(showsChevron: false)
        } else {
            Menu {
                ForEach(options) { option in
                    Button {
                        onSelect(option.id)
                    } label: {
                        if option.isSelected {
                            Label(option.title, systemImage: "checkmark")
                        } else {
                            Text(option.title)
                        }
                        if let detail = option.detail {
                            Text(detail)
                        }
                    }
                }
            } label: {
                label(showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Anderen Tag wählen"))
        }
    }

    private func label(showsChevron: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(font)
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if showsChevron {
                Image(systemName: "chevron.down")
                    .font(.gravity(.footnote, weight: .bold))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .contentShape(.rect)
    }
}

public extension GravityFormat {
    /// „heute“, „gestern“, „vor 3 Tagen“ oder „noch nie“ für das letzte Mal, dass etwas trainiert wurde.
    static func lastDone(_ date: Date?, now: Date = .now, calendar: Calendar = .current) -> String {
        guard let date else { return String(localized: "noch nie") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return switch days {
        case ...0: String(localized: "heute")
        case 1: String(localized: "gestern")
        default: String(localized: "vor \(days) Tagen")
        }
    }
}

#Preview {
    TitleMenu("Pull", font: .gravity(.title, weight: .bold), options: [
        TitleMenuOption(id: UUID(), title: "Push", detail: "gestern", isSelected: false),
        TitleMenuOption(id: UUID(), title: "Pull", detail: "vor 2 Tagen", isSelected: true),
        TitleMenuOption(id: UUID(), title: "Legs", detail: "vor 3 Tagen", isSelected: false),
    ]) { _ in }
        .padding()
        .background(GravityColor.background)
        .gravityTheme()
}
