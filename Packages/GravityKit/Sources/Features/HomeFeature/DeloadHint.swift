import DesignSystem
import ProgressionEngine
import SwiftUI

/// Deload-Hinweis auf Home (AN-13) als eine ruhige Zeile; die Erklärung und „Ausblenden“ stehen
/// im Blatt, das sich beim Tippen öffnet (Jonathans Wahl „Eine Zeile, Details beim Tippen“).
struct DeloadHintRow: View {
    let reason: DeloadReason
    let onDismiss: () -> Void

    @State private var showsDetails = false

    var body: some View {
        Button {
            showsDetails = true
        } label: {
            HStack(spacing: GravitySpacing.small) {
                Image(systemName: "battery.50percent")
                    .font(.gravity(.body, weight: .semibold))
                    .foregroundStyle(GravityColor.Status.warning)
                    .accessibilityHidden(true)
                Text("Zeit für einen Deload?")
                    .font(.gravity(.subheadline, weight: .semibold))
                    .foregroundStyle(GravityColor.textPrimary)
                    .lineLimit(1)
                Text(reason.shortText)
                    .font(.gravity(.footnote))
                    .foregroundStyle(GravityColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.gravity(.footnote, weight: .semibold))
                    .foregroundStyle(GravityColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, GravitySpacing.medium)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panelSurface()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showsDetails) {
            DeloadDetailSheet(reason: reason) {
                showsDetails = false
                onDismiss()
            }
        }
    }
}

/// Erklärung zum Deload-Hinweis mit „Eine Woche ausblenden“.
private struct DeloadDetailSheet: View {
    let reason: DeloadReason
    let onDismiss: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: GravitySpacing.medium) {
                    Image(systemName: "battery.50percent")
                        .font(.gravity(.title2, weight: .semibold))
                        .foregroundStyle(GravityColor.Status.warning)
                        .frame(width: 52, height: 52)
                        .background(GravityColor.Status.warning.opacity(0.16), in: .rect(cornerRadius: 14, style: .continuous))
                    Text("Zeit für einen Deload?")
                        .font(.gravity(.title2, weight: .bold))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text(reason.message)
                        .font(.gravity(.body))
                        .foregroundStyle(GravityColor.textPrimary)
                    Text("Eine Woche mit etwa halbem Volumen hilft bei der Erholung. Nur ein Vorschlag.")
                        .font(.gravity(.subheadline))
                        .foregroundStyle(GravityColor.textSecondary)
                    PrimaryActionButton(String(localized: "Eine Woche ausblenden"), systemImage: "eye.slash", isProminent: false, action: onDismiss)
                        .padding(.top, GravitySpacing.small)
                }
                .padding(GravitySpacing.large)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toolbar {
                CloseToolbarItem { dismiss() }
            }
        }
        .presentationDetents([.medium])
        .gravitySheet()
    }
}

private extension DeloadReason {
    /// Kurzer Grund für die Zeile auf Home.
    var shortText: String {
        switch self {
        case .stagnatingStrength: String(localized: "1RM stagniert")
        case .lowRIR: String(localized: "Sätze zu hart")
        case .plannedDeloadWeek: String(localized: "Laut Plan")
        }
    }
}
