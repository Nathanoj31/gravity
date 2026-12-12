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

    var body: some Scene {
        WindowGroup {
            RootView(router: router, container: container)
                // Logo und Name statt Schwarz, bis die erste Seite steht (danach Skeletons).
                .launchSplash()
                .gravityTheme(accent: accent.color)
                .environment(\.showsStarField, showsStarField)
                .environment(\.surfaceStyle, surfaceStyle)
                .modelContainer(container.modelContainer)
        }
    }
}
