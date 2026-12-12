import DesignSystem
import SwiftUI

/// Kleines Bild der Funktion über einer Intro-Seite (Variante 18 „heute + B“ vom 09.12.2026):
/// zeigt in App-Bausteinen, was der Schritt bringt, z. B. einen abgehakten Satz oder die Pausen-Mitteilung.
struct OnboardingIllustration: View {
    enum Kind {
        case logging
        case health
        case notification
        case ready
    }

    let kind: Kind

    var body: some View {
        content
            .padding(GravitySpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelSurface()
            .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch kind {
        case .logging: logging
        case .health: health
        case .notification: notification
        case .ready: ready
        }
    }

    /// Ein Satz im Training: Gewicht × Wiederholungen und der Haken.
    private var logging: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text("Bankdrücken · Satz 2 von 4")
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
            HStack {
                Text("100 kg × 5")
                    .font(.gravity(size: 30, weight: .bold))
                    .monospacedDigit()
                Spacer()
                Image(systemName: "checkmark")
                    .font(.gravity(.headline, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(GravityColor.Status.success, in: .circle)
            }
            Text("Ein Tipp pro Satz, die Pause startet von allein.")
                .font(.gravity(.footnote))
                .foregroundStyle(GravityColor.textTertiary)
        }
    }

    /// Werte, die aus Health kommen.
    private var health: some View {
        HStack(spacing: GravitySpacing.medium) {
            metric(systemImage: "heart.fill", color: Color(hex: 0xFF375F), value: "128", unit: "bpm", caption: "Puls im Training")
            Divider().frame(height: 44)
            metric(systemImage: "scalemass.fill", color: GravityColor.Data.body, value: "78,4", unit: "kg", caption: "Gewicht")
        }
    }

    private func metric(systemImage: String, color: Color, value: String, unit: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(caption, systemImage: systemImage)
                .font(.gravity(.caption, weight: .semibold))
                .foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.gravity(.title2, weight: .bold))
                    .monospacedDigit()
                Text(unit)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Mitteilung auf dem Sperrbildschirm, wenn die Pause vorbei ist.
    private var notification: some View {
        HStack(alignment: .top, spacing: GravitySpacing.small) {
            GravityAppIcon(size: 36)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Pause vorbei")
                        .font(.gravity(.subheadline, weight: .semibold))
                    Spacer()
                    Text("jetzt")
                        .font(.gravity(.caption))
                        .foregroundStyle(GravityColor.textTertiary)
                }
                Text("Nächster Satz: Bankdrücken, 100 kg × 5")
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
            }
        }
    }

    /// Die Woche mit erledigten Trainingstagen.
    private var ready: some View {
        VStack(alignment: .leading, spacing: GravitySpacing.small) {
            Text("Deine Woche")
                .font(.gravity(.subheadline))
                .foregroundStyle(GravityColor.textSecondary)
            HStack(spacing: GravitySpacing.xSmall) {
                ForEach(Array(["M", "D", "M", "D", "F", "S", "S"].enumerated()), id: \.offset) { index, day in
                    VStack(spacing: 4) {
                        Circle()
                            .fill([0, 2, 4].contains(index) ? GravityColor.Data.strength : GravityColor.surfaceElevated)
                            .frame(width: 26, height: 26)
                        Text(day)
                            .font(.gravity(.caption2))
                            .foregroundStyle(GravityColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 16) {
            OnboardingIllustration(kind: .logging)
            OnboardingIllustration(kind: .health)
            OnboardingIllustration(kind: .notification)
            OnboardingIllustration(kind: .ready)
        }
        .padding()
    }
    .background(GravityColor.background)
    .gravityTheme()
}
