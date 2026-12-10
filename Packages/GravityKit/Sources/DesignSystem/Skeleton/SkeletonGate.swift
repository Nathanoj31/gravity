import SwiftUI

/// Zeigt sofort ein Skeleton und baut die eigentliche Seite erst im nächsten Frame.
///
/// Warum: Viele Seiten rechnen beim ersten Zeichnen (Auswertungen, Diagramme, lange Listen). Ohne Gate
/// hängt dabei die Navigation oder der Tab-Wechsel, und man sieht einen leeren oder alten Bildschirm.
/// Mit Gate erscheint die Seite sofort als Skeleton, und der Inhalt blendet ein, sobald er fertig ist.
///
/// Das Gate wartet nur einmal je Seite: Kommt man zurück, ist der Inhalt sofort da.
///
/// ```swift
/// public var body: some View {
///     SkeletonGate(.list, title: "Verlauf") {
///         content
///     }
/// }
/// ```
public struct SkeletonGate<Content: View>: View {
    private let layout: SkeletonLayout
    private let title: String?
    private let backdrop: ScreenBackdrop?
    private let content: () -> Content

    @State private var isReady = false

    /// - Parameters:
    ///   - layout: Grundform des Skeletons, passend zur fertigen Seite.
    ///   - title: Titel der Navigationsleiste wie auf der fertigen Seite.
    ///   - backdrop: Hintergrund wie auf der fertigen Seite, z. B. `.starField` für Ziele und Abzeichen.
    ///   - content: Die Seite. Wird erst gebaut, wenn das Skeleton zu sehen ist.
    public init(
        _ layout: SkeletonLayout,
        title: String? = nil,
        backdrop: ScreenBackdrop? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.layout = layout
        self.title = title
        self.backdrop = backdrop
        self.content = content
    }

    public var body: some View {
        ZStack {
            if isReady {
                content()
                    .transition(.opacity)
            } else {
                SkeletonScreen(layout, title: title, backdrop: backdrop)
                    .transition(.opacity)
                    .task {
                        // Ein Frame Luft, damit das Skeleton wirklich auf dem Bildschirm ist,
                        // bevor die teure Seite den Hauptthread belegt.
                        try? await Task.sleep(for: .milliseconds(16))
                        withAnimation(.easeOut(duration: 0.18)) { isReady = true }
                    }
            }
        }
    }
}

public extension View {
    /// Kurzform für `SkeletonGate` um eine ganze Seite.
    func skeletonGate(_ layout: SkeletonLayout, title: String? = nil) -> some View {
        SkeletonGate(layout, title: title) { self }
    }
}
