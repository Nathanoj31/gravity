import SwiftUI

/// Startbildschirm: Logo und „Gravity“ auf dem App-Hintergrund, solange die App ihre Daten lädt.
///
/// Übernimmt nahtlos vom System-Startbild (`UILaunchScreen` in Config/Info.plist: Farbe
/// `LaunchBackground`, Bild `LaunchLogo`): gleiche Farbe, Logo gleich groß und genau in der Mitte.
/// Nur der Name blendet zusätzlich ein. Das Bild erzeugt `tools/app-icon/launch.js`.
public struct GravitySplash: View {
    /// Muss zur Größe in `tools/app-icon/launch.js` passen.
    public static let logoSize: CGFloat = 112

    @State private var showsName = false

    public init() {}

    public var body: some View {
        ZStack {
            GravityColor.background
            GravityLogo()
                .frame(width: Self.logoSize, height: Self.logoSize)
                // Der Name hängt unter dem Logo, ohne es aus der Mitte zu schieben.
                .overlay(alignment: .bottom) {
                    Text(verbatim: "Gravity")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(GravityColor.textPrimary)
                        .fixedSize()
                        .opacity(showsName ? 1 : 0)
                        .offset(y: showsName ? 30 : 38)
                }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Gravity"))
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) { showsName = true }
        }
    }
}

public extension View {
    /// Legt beim Start den `GravitySplash` über die App und blendet ihn aus, sobald die erste Seite steht.
    ///
    /// - Parameter minimumDuration: So lange bleibt er mindestens, damit Logo und Name nicht nur aufblitzen.
    func launchSplash(minimumDuration: Duration = .milliseconds(700)) -> some View {
        modifier(LaunchSplashModifier(minimumDuration: minimumDuration))
    }
}

private struct LaunchSplashModifier: ViewModifier {
    let minimumDuration: Duration
    @State private var isVisible = true

    func body(content: Content) -> some View {
        content
            .overlay {
                if isVisible {
                    GravitySplash()
                        .transition(.opacity)
                }
            }
            .task {
                // Läuft erst, wenn die App ihren ersten Frame gezeichnet hat; die Wartezeit lässt den
                // Tabs Zeit für ihr Skeleton bzw. ihre Daten.
                try? await Task.sleep(for: minimumDuration)
                withAnimation(.easeInOut(duration: 0.35)) { isVisible = false }
            }
    }
}

#Preview {
    GravitySplash()
}
