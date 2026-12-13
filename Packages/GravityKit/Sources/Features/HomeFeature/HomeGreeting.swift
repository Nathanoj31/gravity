import DesignSystem
import SwiftUI

/// Oberster Teil von Home (Design-Runde 4, 5B): Datum, „Guten Abend, Jonathan“ und darunter, was heute dran ist.
/// Ersetzt den großen Titel „Home“; der Profil-Knopf bleibt oben rechts in der Leiste.
struct HomeGreeting: View {
    let now: Date
    @AppStorage(ProfileSettings.nameKey) private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.xxSmall) {
            Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.gravity(.subheadline, weight: .medium))
                .foregroundStyle(GravityColor.textSecondary)
            Text(greeting)
                .font(.gravity(.largeTitle, weight: .bold))
                .foregroundStyle(GravityColor.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// „Guten Abend,\nJonathan“; ohne Namen nur der Gruß.
    private var greeting: String {
        let first = name.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").first.map(String.init)
        guard let first, !first.isEmpty else { return salutation }
        return "\(salutation),\n\(first)"
    }

    private var salutation: String {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<11: String(localized: "Guten Morgen")
        case 11..<18: String(localized: "Hallo")
        case 18..<23: String(localized: "Guten Abend")
        default: String(localized: "Gute Nacht")
        }
    }
}
