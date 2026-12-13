import DesignSystem
import SwiftData
import SwiftUI

@main
struct GravityApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var launch = AppLaunch.start()
    @State private var router = AppRouter()
    @AppStorage(AccentChoice.storageKey) private var accent = AccentChoice.red
    @AppStorage(ScreenBackdrop.starFieldSettingKey) private var showsStarField = true

    init() {
        // Sora auch in den Titeln der Navigationsleisten, bevor die erste Leiste entsteht.
        GravityTypeface.applyToNavigationBars()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch launch {
                case .ready(let container):
                    RootView(router: router, container: container)
                        // Logo und Name statt Schwarz, bis die erste Seite steht (danach Skeletons).
                        .launchSplash()
                        .modelContainer(container.modelContainer)
                case .failed(let message):
                    // Statt Absturz: Daten bleiben erhalten, Backup lässt sich einspielen (F4).
                    DatabaseRescueView(message: message) { launch = $0 }
                }
            }
            .gravityTheme(accent: accent.color)
            .environment(\.showsStarField, showsStarField)
        }
    }
}
