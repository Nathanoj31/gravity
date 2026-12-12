import Domain
import SceneKit
import SwiftUI
import UIKit

/// Blickrichtung auf den 3D-Körper.
public enum BodyFacing: String, CaseIterable, Identifiable, Sendable {
    case front
    case back

    public var id: Self { self }

    public var title: String {
        switch self {
        case .front: "Vorne"
        case .back: "Hinten"
        }
    }

    /// Drehung des Körpers um die senkrechte Achse.
    var angle: Float {
        switch self {
        case .front: 0
        case .back: .pi
        }
    }
}

public extension MuscleGroup {
    /// Seite, auf der die Muskelgruppe am besten zu sehen ist.
    var visibleSide: BodyFacing {
        switch self {
        case .rearDelts, .lats, .upperBack, .lowerBack, .triceps, .glutes, .hamstrings, .calves: .back
        case .chest, .frontDelts, .sideDelts, .biceps, .forearms, .abs, .quads, .adductors, .abductors: .front
        }
    }
}

/// 3D-Körper, dessen Muskelgruppen nach `color` gefärbt sind (BO-03, BO-04).
///
/// Interaktiv lässt er sich seitlich wischend drehen; ein Tipp auf einen Muskel setzt `selection`.
/// Ändert sich `facing`, dreht er sich zur Vorder- oder Rückseite.
public struct MuscleBodyView: View {
    private let facing: BodyFacing
    private let isInteractive: Bool
    private let autoRotates: Bool
    private let selection: Binding<MuscleGroup?>?
    private let color: (MuscleGroup) -> Color

    public init(
        facing: BodyFacing = .front,
        isInteractive: Bool = true,
        autoRotates: Bool = false,
        selection: Binding<MuscleGroup?>? = nil,
        color: @escaping (MuscleGroup) -> Color
    ) {
        self.facing = facing
        self.isInteractive = isInteractive
        self.autoRotates = autoRotates
        self.selection = selection
        self.color = color
    }

    public var body: some View {
        switch BodyModel.bundled {
        case let .success(model):
            BodySceneRepresentable(
                model: model,
                facing: facing,
                isInteractive: isInteractive,
                autoRotates: autoRotates,
                colors: Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, UIColor(color($0))) }),
                selection: selection
            )
            .aspectRatio(0.5, contentMode: .fit)
            .accessibilityElement()
            .accessibilityLabel("3D-Körper mit Muskelgruppen")
            .accessibilityHint(isInteractive ? "Seitlich wischen zum Drehen, Muskel antippen für Details" : "")
        case .failure:
            Image(systemName: "figure.stand")
                .font(.gravity(size: 64))
                .foregroundStyle(GravityColor.textTertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - SceneKit-Brücke

private struct BodySceneRepresentable: UIViewRepresentable {
    let model: BodyModel
    let facing: BodyFacing
    let isInteractive: Bool
    let autoRotates: Bool
    let colors: [MuscleGroup: UIColor]
    let selection: Binding<MuscleGroup?>?

    func makeCoordinator() -> Coordinator {
        Coordinator(scene: MuscleBodyScene(model: model), facing: facing)
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene.scene
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = false

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap(_:))))

        context.coordinator.scene.pivot.eulerAngles.y = facing.angle
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let coordinator = context.coordinator
        coordinator.selection = selection
        view.isUserInteractionEnabled = isInteractive
        coordinator.scene.apply(colors: colors, selection: selection?.wrappedValue)
        coordinator.turn(to: facing)
        coordinator.setAutoRotation(autoRotates)
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let scene: MuscleBodyScene
        var selection: Binding<MuscleGroup?>?
        private var facing: BodyFacing
        private var isAutoRotating = false

        private static let spinKey = "spin"
        private static let autoRotationKey = "autoRotation"

        init(scene: MuscleBodyScene, facing: BodyFacing) {
            self.scene = scene
            self.facing = facing
        }

        /// Dreht auf kürzestem Weg zur gewünschten Seite, wenn sie sich geändert hat.
        func turn(to newFacing: BodyFacing) {
            guard newFacing != facing else { return }
            facing = newFacing
            let pivot = scene.pivot
            pivot.removeAction(forKey: Self.spinKey)
            let current = pivot.eulerAngles.y
            var delta = (newFacing.angle - current).truncatingRemainder(dividingBy: 2 * .pi)
            if delta > .pi { delta -= 2 * .pi }
            if delta < -.pi { delta += 2 * .pi }
            let action = SCNAction.rotateBy(x: 0, y: CGFloat(delta), z: 0, duration: 0.6)
            action.timingMode = .easeInEaseOut
            pivot.runAction(action, forKey: Self.spinKey)
        }

        func setAutoRotation(_ enabled: Bool) {
            guard enabled != isAutoRotating else { return }
            isAutoRotating = enabled
            if enabled {
                let turn = SCNAction.rotateBy(x: 0, y: 2 * .pi, z: 0, duration: 24)
                scene.pivot.runAction(.repeatForever(turn), forKey: Self.autoRotationKey)
            } else {
                scene.pivot.removeAction(forKey: Self.autoRotationKey)
            }
        }

        @objc func pan(_ gesture: UIPanGestureRecognizer) {
            let pivot = scene.pivot
            switch gesture.state {
            case .began:
                pivot.removeAction(forKey: Self.spinKey)
                pivot.removeAction(forKey: Self.autoRotationKey)
                isAutoRotating = false
            case .changed:
                let translation = gesture.translation(in: gesture.view)
                pivot.eulerAngles.y += Float(translation.x) * 0.012
                gesture.setTranslation(.zero, in: gesture.view)
            case .ended:
                // Schwung mitnehmen und sanft auslaufen lassen.
                let velocity = gesture.velocity(in: gesture.view).x
                let spin = SCNAction.rotateBy(x: 0, y: velocity * 0.0025, z: 0, duration: 0.8)
                spin.timingMode = .easeOut
                pivot.runAction(spin, forKey: Self.spinKey)
            default:
                break
            }
        }

        @objc func tap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? SCNView else { return }
            let hits = view.hitTest(gesture.location(in: view), options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
            let muscle = hits.first.flatMap(MuscleBodyScene.muscle(at:))
            // Erneuter Tipp auf denselben Muskel hebt die Auswahl auf.
            selection?.wrappedValue = muscle == selection?.wrappedValue ? nil : muscle
        }

        /// Nur seitliches Wischen dreht den Körper; senkrechtes bleibt beim Scrollen.
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}

#Preview {
    MuscleBodyView { muscle in
        switch muscle {
        case .chest, .frontDelts: GravityColor.recovery(percent: 15)
        case .quads, .triceps: GravityColor.recovery(percent: 55)
        default: GravityColor.recovery(percent: 100)
        }
    }
    .frame(height: 420)
    .background(GravityColor.background)
    .gravityTheme()
}
