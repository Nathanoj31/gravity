import DesignSystem
import SwiftData
import SwiftUI

@main
struct GravityApp: App {
    @State private var container = AppContainer()
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView(router: router, container: container)
                .gravityTheme()
                .modelContainer(container.modelContainer)
        }
    }
}
