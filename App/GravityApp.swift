import DesignSystem
import SwiftData
import SwiftUI

@main
struct GravityApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var container = AppContainer()
    @State private var router = AppRouter()
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.red
    @AppStorage(ScreenBackdrop.starFieldSettingKey) private var showsStarField = true
    @AppStorage(SurfaceStyle.storageKey) private var surfaceStyle = SurfaceStyle.boxes
    @AppStorage(FontChoice.storageKey) private var fontChoice = FontChoice.system

    var body: some Scene {
        WindowGroup {
            RootView(router: router, container: container)
                // Schriftwahl wird beim Zeichnen gelesen (`Font.gravity`): neu aufbauen, wenn sie wechselt.
                .id(fontChoice)
                .onAppear { fontChoice.applyToNavigationBars() }
                .onChange(of: fontChoice) { _, choice in choice.applyToNavigationBars() }
                // Logo und Name statt Schwarz, bis die erste Seite steht (danach Skeletons).
                .launchSplash()
                .gravityTheme(accent: accent.color)
                .environment(\.showsStarField, showsStarField)
                .environment(\.surfaceStyle, surfaceStyle)
                .modelContainer(container.modelContainer)
        }
    }
}
