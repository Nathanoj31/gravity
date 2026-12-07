import SwiftUI

// Kopfbereich-System (docs/design-system.md, Abschnitt „Kopfbereich“):
//
// | Art des Screens        | links                 | rechts                                              |
// |------------------------|-----------------------|-----------------------------------------------------|
// | Tab-Startseite         | nichts                | nur Profil-Knopf (setzt das App-Target)             |
// | gepushte Seite         | System-Zurück         | höchstens eine Aktion als Symbol + `MoreMenuToolbarItem` |
// | Sheet (modal)          | `CloseToolbarItem` (X)| `ConfirmToolbarItem` (✓), wenn es etwas zu sichern gibt |
// | Vollbild (Training)    | eigener Kopf im Inhalt                                                      |
//
// Aktionen einer Tab-Startseite stehen im Inhalt (`ActionChipRow`, `SectionHeader` mit „+“),
// nicht in der Navigationsleiste.

/// Schließen-Knopf (X) oben links in einem Sheet. Verwirft Änderungen, wenn das Sheet etwas bearbeitet.
public struct CloseToolbarItem: ToolbarContent {
    private let title: String
    private let action: () -> Void

    /// - Parameter title: Für VoiceOver, z. B. „Abbrechen“ bei Eingabe-Sheets. Sichtbar ist nur das X.
    public init(_ title: String = String(localized: "Schließen"), action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button(title, systemImage: "xmark", action: action)
                .labelStyle(.iconOnly)
                .tint(GravityColor.textPrimary)
        }
    }
}

/// Bestätigen-Knopf oben rechts in einem Sheet. Neutral weiß wie das X links: Die Akzentfarbe
/// bleibt der einen Hauptaktion im Inhalt vorbehalten (docs/design-system.md, Abschnitt „Farben“).
///
/// Standard ist ein Häkchen; wenn der Titel etwas Wichtiges sagt (z. B. „Weiter“ oder „Hinzufügen (3)“),
/// mit `systemImage: nil` als Text zeigen.
public struct ConfirmToolbarItem: ToolbarContent {
    private let title: String
    private let systemImage: String?
    private let isEnabled: Bool
    private let action: () -> Void

    public init(
        _ title: String = String(localized: "Fertig"),
        systemImage: String? = "checkmark",
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Group {
                if let systemImage {
                    Button(title, systemImage: systemImage, action: action)
                        .labelStyle(.iconOnly)
                } else {
                    Button(title, action: action)
                }
            }
            .fontWeight(.semibold)
            .tint(GravityColor.textPrimary)
            .disabled(!isEnabled)
        }
    }
}

/// „Mehr“-Menü (…) oben rechts auf einer gepushten Seite oder in einem Sheet. Sammelt alle Aktionen,
/// die keine eigene Schaltfläche brauchen: Umbenennen, Duplizieren, Löschen usw.
public struct MoreMenuToolbarItem<Content: View>: ToolbarContent {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu(String(localized: "Mehr"), systemImage: "ellipsis") {
                content
            }
            .tint(GravityColor.textPrimary)
        }
    }
}

/// Die eine direkte Aktion einer gepushten Seite als Symbol oben rechts, z. B. „Favorit“ oder „Bearbeiten“.
/// Steht links neben einem `MoreMenuToolbarItem`, wenn es eines gibt.
public struct ScreenActionToolbarItem: ToolbarContent {
    private let title: String
    private let systemImage: String
    private let action: () -> Void

    public init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button(title, systemImage: systemImage, action: action)
                .labelStyle(.iconOnly)
                .tint(GravityColor.textPrimary)
        }
    }
}
