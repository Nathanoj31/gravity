import SwiftUI

/// Grundgerüst eines Tab-Bildschirms: großer Titel, dunkler Hintergrund,
/// scrollender Inhalt mit einheitlichen Rändern.
public struct GravityScreen<Content: View>: View {
    private let title: String
    private let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GravitySpacing.large) {
                content
            }
            .padding(.horizontal, GravitySpacing.screenHorizontal)
            .padding(.bottom, GravitySpacing.xLarge)
        }
        .scrollIndicators(.hidden)
        .background(GravityColor.background)
        .navigationTitle(title)
    }
}

public extension View {
    /// Setzt das Gravity-Theme: Dark Mode und Akzentfarbe (RA-06, SE-02).
    func gravityTheme(accent: Color = GravityColor.accentDefault) -> some View {
        self
            .preferredColorScheme(.dark)
            .tint(accent)
    }
}
