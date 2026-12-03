import SwiftUI

/// Baut eine Auswahl-Ansicht aus einem anderen Feature, z. B. die Übungsauswahl.
///
/// Features kennen sich nicht gegenseitig (architecture.md, Abschnitt 2.1). Das App-Target
/// erzeugt den Provider und reicht ihn an die Features weiter, die etwas auswählen lassen.
public struct PickerProvider<Item> {
    public let make: @MainActor (_ onPick: @escaping @MainActor (Item) -> Void) -> AnyView

    public init(make: @escaping @MainActor (_ onPick: @escaping @MainActor (Item) -> Void) -> AnyView) {
        self.make = make
    }
}
