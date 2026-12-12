import SwiftUI

/// Name des Nutzers für Profilkarte und Profil-Knopf. Wird in den Einstellungen unter „Profil“ eingetragen.
public enum ProfileSettings {
    public static let nameKey = "profile.name"

    /// Erster Buchstabe des Namens, groß; ohne Namen `nil`.
    public static func initial(of name: String) -> String? {
        name.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0).uppercased() }
    }
}

/// Runder Kreis mit der Initiale des Namens (Variante 22A vom 09.12.2026).
/// Ohne Namen zeigt er das Personen-Symbol.
public struct ProfileAvatar: View {
    /// `filled`: graue Kreisfläche (Profilkarte). `plain`: nur das weiße Symbol mit feinem Ring, ohne Fläche,
    /// für den Profil-Knopf oben rechts (Jonathan 11.12.2026: keine Box um das Symbol).
    public enum Style: Sendable {
        case filled
        case plain
    }

    @AppStorage(ProfileSettings.nameKey) private var name = ""
    private let size: CGFloat
    private let style: Style

    public init(size: CGFloat = 32, style: Style = .filled) {
        self.size = size
        self.style = style
    }

    public var body: some View {
        let initial = ProfileSettings.initial(of: name)
        ZStack {
            switch style {
            case .filled:
                Circle()
                    .fill(GravityColor.surfaceElevated)
            case .plain:
                // Ohne Namen ist `person.crop.circle` schon das ganze Symbol, ein eigener Ring wäre doppelt.
                if initial != nil {
                    Circle()
                        .strokeBorder(GravityColor.textPrimary, lineWidth: 1.5)
                }
            }
            if let initial {
                Text(initial)
                    .font(.gravity(size: size * 0.45, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
            } else if style == .plain {
                Image(systemName: "person.crop.circle")
                    .font(.gravity(size: size * 0.9, weight: .regular))
                    .foregroundStyle(GravityColor.textPrimary)
            } else {
                Image(systemName: "person.fill")
                    .font(.gravity(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        ProfileAvatar()
        ProfileAvatar(size: 56)
        ProfileAvatar(style: .plain)
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}
