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
    @AppStorage(SurfaceStyle.storageKey) private var surfaceStyle = SurfaceStyle.cornerMarks
    @AppStorage(FontChoice.storageKey) private var fontChoice = FontChoice.sora
    @AppStorage(BackdropTheme.storageKey) private var backdropTheme = BackdropTheme.oled
    @AppStorage(ListRowStyle.storageKey) private var listRowStyle = ListRowStyle.symbolOnly

    init() {
        // Neue Standardwerte der Design-Runde 4 einmal setzen, bevor @AppStorage sie liest.
        DesignRevision.applyDefaultsIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch launch {
                case .ready(let container):
                    RootView(router: router, container: container)
                        // Schrift und Hintergrund werden beim Zeichnen gelesen (`Font.gravity`, `GravityColor`):
                        // neu aufbauen, wenn sie wechseln.
                        .id("\(fontChoice.rawValue)-\(backdropTheme.rawValue)")
                        .onAppear { fontChoice.applyToNavigationBars() }
                        .onChange(of: fontChoice) { _, choice in choice.applyToNavigationBars() }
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
            .environment(\.surfaceStyle, surfaceStyle)
            .environment(\.listRowStyle, listRowStyle)
        }
    }
}
