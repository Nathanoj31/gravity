import SwiftUI

public extension View {
    /// Für jeden scrollenden Hauptinhalt unter der schwebenden Tab-Leiste oder über schwebenden Knöpfen:
    /// ein Puffer unter dem letzten Element und ein weicher Übergang in den Hintergrund. So liegt nie
    /// Text oder eine Kartenkante direkt unter der Tab-Leiste, dem Such-Knopf oder einer `BottomActionBar`.
    ///
    /// `GravityScreen`, `DetailScreen` und `GravityList` setzen das selbst. Eigene `ScrollView`s brauchen es einmal.
    func floatingControlsInset() -> some View {
        self
            .contentMargins(.bottom, GravitySpacing.scrollEndPadding, for: .scrollContent)
            .overlay(alignment: .bottom) { BottomFade() }
    }
}

/// Verlauf vom transparenten in den dunklen Hintergrund, vom Rand des Safe Area bis zur Unterkante.
/// Liegt hinter den schwebenden Bedienelementen (sie werden später gezeichnet) und fängt keine Berührungen ab.
struct BottomFade: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: GravityColor.background.opacity(0), location: 0),
                .init(color: GravityColor.background.opacity(0.94), location: 0.45),
                .init(color: GravityColor.background, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(maxWidth: .infinity)
        .frame(height: GravitySpacing.bottomFadeHeight)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
