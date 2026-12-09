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
    @AppStorage(ProfileSettings.nameKey) private var name = ""
    private let size: CGFloat

    public init(size: CGFloat = 32) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(GravityColor.surfaceElevated)
            if let initial = ProfileSettings.initial(of: name) {
                Text(initial)
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(GravityColor.textPrimary)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.42, weight: .semibold))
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
    }
    .padding()
    .background(GravityColor.background)
    .gravityTheme()
}
