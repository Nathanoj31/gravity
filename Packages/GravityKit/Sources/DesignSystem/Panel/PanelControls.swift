import SwiftUI

// Panel-Zeilen mit Bedienelement rechts: Schalter, Aktion, Unterseite, Plus/Minus, Auswahl.
// Alle bauen auf `PanelItem` auf, damit Symbol, Titel und Höhe überall gleich sind.

/// Zeile mit Schalter rechts.
public struct PanelToggleRow: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String?
    private let tint: Color
    @Binding private var isOn: Bool

    public init(title: String, subtitle: String? = nil, systemImage: String?, tint: Color, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        _isOn = isOn
    }

    public var body: some View {
        PanelItem(title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
        }
    }
}

/// Zeile, die eine Aktion auslöst; zeigt während der Arbeit einen Ladekreis.
public struct PanelButtonRow: View {
    private let title: String
    private let subtitle: String?
    private let systemImage: String?
    private let tint: Color
    private let isWorking: Bool
    private let action: () -> Void

    public init(
        title: String,
        subtitle: String? = nil,
        systemImage: String?,
        tint: Color,
        isWorking: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.tint = tint
        self.isWorking = isWorking
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            PanelItem(title, subtitle: subtitle, systemImage: systemImage, tint: tint) {
                if isWorking {
                    ProgressView()
                } else {
                    PanelChevron()
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isWorking)
    }
}

/// Zeile, die eine Unterseite öffnet.
public struct PanelLinkRow<Destination: View>: View {
    private let title: String
    private let subtitle: String?
    private let value: String?
    private let valueColor: Color?
    private let systemImage: String?
    private let tint: Color
    private let destination: () -> Destination
    @Environment(\.listRowStyle) private var listStyle

    /// - Parameters:
    ///   - value: Aktueller Stand rechts vor dem Pfeil, z. B. „kg · km“ oder „90 s“.
    ///   - valueColor: Färbt den Wert und setzt einen Statuspunkt davor, z. B. grün für „Verbunden“.
    public init(
        title: String,
        subtitle: String? = nil,
        value: String? = nil,
        valueColor: Color? = nil,
        systemImage: String?,
        tint: Color,
        @ViewBuilder destination: @escaping () -> Destination
    ) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.valueColor = valueColor
        self.systemImage = systemImage
        self.tint = tint
        self.destination = destination
    }

    public var body: some View {
        // Listen-Stil E: der Wert steht als zweite Zeile unter dem Titel statt rechts.
        let valueBelow = listStyle == .twoLine && subtitle == nil && value != nil
        NavigationLink(destination: destination) {
            PanelItem(title, subtitle: valueBelow ? value : subtitle, systemImage: systemImage, tint: tint) {
                if let value, !valueBelow {
                    PanelValueText(value, color: valueColor)
                }
                PanelChevron()
            }
        }
        .buttonStyle(.plain)
    }
}

/// Wert rechts in einer Zeile; mit Farbe als Status („● Verbunden“).
public struct PanelValueText: View {
    private let text: String
    private let color: Color?

    public init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let color {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
            }
            Text(text)
                .lineLimit(1)
                .monospacedDigit()
        }
        .font(.gravity(.subheadline))
        .foregroundStyle(color ?? GravityColor.textSecondary)
    }
}

/// Zeile mit Wert als Unterzeile und Plus/Minus rechts.
public struct PanelStepperRow<Value: Strideable>: View {
    private let title: String
    private let systemImage: String?
    private let tint: Color
    @Binding private var value: Value
    private let range: ClosedRange<Value>
    private let step: Value.Stride
    private let format: (Value) -> String

    public init(
        title: String,
        systemImage: String?,
        tint: Color,
        value: Binding<Value>,
        range: ClosedRange<Value>,
        step: Value.Stride,
        format: @escaping (Value) -> String
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        _value = value
        self.range = range
        self.step = step
        self.format = format
    }

    public var body: some View {
        PanelItem(title, subtitle: format(value), systemImage: systemImage, tint: tint) {
            Stepper(title, value: $value, in: range, step: step)
                .labelsHidden()
        }
    }
}

/// Zeile mit Auswahlmenü rechts, z. B. Typ oder Gerät einer Übung.
public struct PanelPickerRow<Value: Hashable, Options: View>: View {
    private let title: String
    private let systemImage: String?
    private let tint: Color
    @Binding private var selection: Value
    private let options: Options

    public init(
        title: String,
        systemImage: String?,
        tint: Color,
        selection: Binding<Value>,
        @ViewBuilder options: () -> Options
    ) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        _selection = selection
        self.options = options()
    }

    public var body: some View {
        PanelItem(title, systemImage: systemImage, tint: tint) {
            Picker(title, selection: $selection) {
                options
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .tint(GravityColor.textSecondary)
        }
    }
}

/// Eingabefeld als Panel-Zeile, z. B. Name einer Übung oder eines Plans.
public struct PanelTextField: View {
    private let title: String
    @Binding private var text: String
    private let axis: Axis

    public init(_ title: String, text: Binding<String>, axis: Axis = .horizontal) {
        self.title = title
        _text = text
        self.axis = axis
    }

    public var body: some View {
        TextField(title, text: $text, axis: axis)
            .font(.gravity(.body))
            .foregroundStyle(GravityColor.textPrimary)
            .frame(minHeight: PanelMetrics.rowMinHeight)
    }
}

/// Letzte Zeile eines Panels, die etwas hinzufügt, z. B. „Notiz hinzufügen“.
public struct PanelAddRow: View {
    private let title: String
    private let action: () -> Void

    public init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "plus")
                    .font(.gravity(.subheadline, weight: .bold))
                    .frame(width: PanelMetrics.iconSize, height: PanelMetrics.iconSize)
                    .background(GravityColor.surfaceElevated, in: .rect(cornerRadius: GravityRadius.icon, style: .continuous))
                Text(title)
                    .font(.gravity(.body, weight: .medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(GravityColor.Action.secondary)
            .frame(minHeight: PanelMetrics.rowMinHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
