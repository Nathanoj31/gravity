import SwiftUI

/// Startbildschirm: Logo und „Gravity“ auf dem App-Hintergrund, solange die App ihre Daten lädt.
///
/// Übernimmt nahtlos vom System-Startbild (`UILaunchScreen` in Config/Info.plist: Farbe
/// `LaunchBackground`, Bild `LaunchLogo`): gleiche Farbe, Logo gleich groß und genau in der Mitte.
/// Nur der Name blendet zusätzlich ein, sofort mit dem ersten Frame. Das Bild erzeugt `tools/app-icon/launch.js`.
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
                        .font(.gravity(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(GravityColor.textPrimary)
                        .fixedSize()
                        .opacity(showsName ? 1 : 0)
                        .offset(y: 30)
                }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Gravity"))
        // Der Name kommt direkt mit dem ersten Frame, nur ganz kurz weich eingeblendet.
        .onAppear {
            withAnimation(.easeOut(duration: 0.15)) { showsName = true }
        }
    }
}

public extension View {
    /// Legt beim Start den `GravitySplash` über die App und blendet ihn aus, sobald die erste Seite steht.
    ///
    /// - Parameter minimumDuration: So lange bleibt er mindestens, damit man „Gravity“ in Ruhe lesen kann
    ///   (Jonathan: 0,9 s waren zu kurz).
    func launchSplash(minimumDuration: Duration = .milliseconds(1600)) -> some View {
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
