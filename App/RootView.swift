import BodyFeature
import DesignSystem
import HistoryFeature
import HomeFeature
import PlansFeature
import SearchFeature
import SettingsFeature
import SwiftUI

/// Wurzel der App: schwebende Pill-Navigation mit vier Tabs und rundem
/// Such-Button unten rechts (NAV-01, NAV-02), Profil-Button oben rechts (NAV-04).
///
/// Ab iOS 26 zeichnet `TabView` die Leiste als schwebende Liquid-Glass-Pill, und ein
/// Tab mit `role: .search` erscheint als eigener runder Button rechts daneben.
/// Die „Läuft gerade“-Leiste (NAV-03) kommt in M1 über `tabViewBottomAccessory`.
struct RootView: View {
    @Bindable var router: AppRouter
    let container: AppContainer

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house.fill", value: AppTab.home) {
                tabRoot { HomeView { router.handle($0) } }
            }
            Tab("Training", systemImage: "dumbbell.fill", value: AppTab.training) {
                tabRoot { TrainingView() }
            }
            Tab("Verlauf", systemImage: "chart.bar.xaxis", value: AppTab.history) {
                tabRoot { HistoryView() }
            }
            Tab("Körper", systemImage: "figure.stand", value: AppTab.body) {
                tabRoot { BodyView() }
            }
            Tab(value: AppTab.search, role: .search) {
                NavigationStack { SearchView() }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .sheet(item: $router.presentedSheet) { sheet in
            switch sheet {
            case .settings:
                NavigationStack {
                    SettingsView(info: container.settingsInfo)
                }
                .gravityTheme()
            }
        }
        .onOpenURL { url in
            router.handle(url: url)
        }
    }

    /// Navigations-Stack eines Tabs mit dem Profil-Button oben rechts.
    private func tabRoot<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            router.navigate(to: .settings)
                        } label: {
                            Image(systemName: "person.crop.circle")
                        }
                        .accessibilityLabel("Einstellungen")
                    }
                }
        }
    }
}
