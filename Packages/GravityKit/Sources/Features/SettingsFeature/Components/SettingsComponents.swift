import DesignSystem
import SwiftUI

/// Bausteine der Einstellungen: Gruppen auf einer durchgehenden Fläche mit feinen Trennlinien
/// statt einzelner Boxen, Zeilen mit farbigem Symbol links und Bedienelement rechts.

/// Maße, die alle Zeilen teilen, damit Symbole und Trennlinien bündig sind.
enum SettingsMetrics {
    static let iconSize: CGFloat = 32
    static let rowHorizontal: CGFloat = 16
    static let rowVertical: CGFloat = 12
    static let rowMinHeight: CGFloat = 56
    /// Trennlinien beginnen erst nach dem Symbol.
    static let dividerInset: CGFloat = rowHorizontal + iconSize + GravitySpacing.small
}

/// Mehrere Zeilen auf einer gemeinsamen Fläche, optional mit Titel darüber und Erklärung darunter.
/// Zwischen zwei sichtbaren Zeilen setzt die Gruppe selbst eine Trennlinie.
struct SettingsGroup<Content: View>: View {
    private let title: String?
    private let footer: String?
    private let isBusy: Bool
    private let content: Content

    init(_ title: String? = nil, footer: String? = nil, isBusy: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.isBusy = isBusy
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xSmall) {
            if let title {
                HStack(spacing: GravitySpacing.xSmall) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GravityColor.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    if isBusy {
                        ProgressView().controlSize(.mini)
                    }
                }
                .padding(.horizontal, GravitySpacing.xxSmall)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { subviews in
                    ForEach(subviews) { subview in
                        subview
                        if subview.id != subviews.last?.id {
                            Divider()
                                .overlay(GravityColor.surfaceElevated)
                                .padding(.leading, SettingsMetrics.dividerInset)
                        }
                    }
                }
            }
            .background(GravityColor.surface, in: .rect(cornerRadius: GravityRadius.tile, style: .continuous))
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(GravityColor.textTertiary)
                    .padding(.horizontal, GravitySpacing.xxSmall)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Farbiges Symbol auf getönter Fläche.
struct SettingsIcon: View {
    let systemImage: String
    let tint: Color

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: SettingsMetrics.iconSize, height: SettingsMetrics.iconSize)
            .background(tint.opacity(0.18), in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Eine Zeile: Symbol, Titel mit optionaler Unterzeile, rechts beliebiger Inhalt.
struct SettingsRow<Trailing: View>: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String
    private let tint: Color
    private let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        systemImage: String,
        tint: Color,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: GravitySpacing.small) {
            SettingsIcon(systemImage: systemImage, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(GravityColor.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(GravityColor.textSecondary)
                }
            }
            Spacer(minLength: GravitySpacing.xSmall)
            trailing
        }
        .padding(.horizontal, SettingsMetrics.rowHorizontal)
        .padding(.vertical, SettingsMetrics.rowVertical)
        .frame(minHeight: SettingsMetrics.rowMinHeight)
        .contentShape(.rect)
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, systemImage: String, tint: Color) {
        self.init(title, subtitle: subtitle, systemImage: systemImage, tint: tint) { EmptyView() }
    }
}

/// Zeile mit Schalter rechts.
struct SettingsToggleRow: View {
    let title: String
    var subtitle: String?
    let systemImage: String
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
        }
    }
}

/// Zeile, die eine Aktion auslöst; zeigt während der Arbeit einen Ladekreis.
struct SettingsButtonRow: View {
    let title: String
    var subtitle: String?
    let systemImage: String
    let tint: Color
    var isWorking = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRow(title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
                if isWorking {
                    ProgressView()
                } else {
                    SettingsChevron()
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
    }
}

/// Zeile, die eine Unterseite öffnet.
struct SettingsLinkRow<Destination: View>: View {
    let title: String
    var subtitle: String?
    let systemImage: String
    let tint: Color
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            SettingsRow(title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
                SettingsChevron()
            }
        }
        .buttonStyle(.plain)
    }
}

/// Zeile mit Wert und Plus/Minus rechts.
struct SettingsStepperRow<Value: Strideable>: View {
    let title: String
    let systemImage: String
    let tint: Color
    @Binding var value: Value
    let range: ClosedRange<Value>
    let step: Value.Stride
    let format: (Value) -> String

    var body: some View {
        SettingsRow(title, subtitle: format(value), systemImage: systemImage, tint: tint) {
            Stepper(title, value: $value, in: range, step: step)
                .labelsHidden()
        }
    }
}

/// Hinweis- oder Fehlertext als eigene Zeile.
struct SettingsNote: View {
    let text: String
    var systemImage: String?
    var color: Color = GravityColor.textSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: GravitySpacing.xSmall) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .foregroundStyle(color)
        .padding(.horizontal, SettingsMetrics.rowHorizontal)
        .padding(.vertical, SettingsMetrics.rowVertical)
    }
}

struct SettingsChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GravityColor.textTertiary)
            .accessibilityHidden(true)
    }
}

/// Kleiner Status-Chip im Kopf der Einstellungen.
struct SettingsStatusChip: View {
    let title: String
    let systemImage: String
    let isActive: Bool

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(isActive ? GravityColor.recovery : GravityColor.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                (isActive ? GravityColor.recovery.opacity(0.16) : GravityColor.surfaceElevated),
                in: .capsule
            )
    }
}
