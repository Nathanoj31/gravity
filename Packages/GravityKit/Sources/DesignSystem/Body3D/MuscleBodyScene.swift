import Domain
import SceneKit
import UIKit

/// SceneKit-Szene mit dem 3D-Körper: ein Knoten je Muskelgruppe, Kamera und Licht.
///
/// Die Szene kennt keine Daten; Farben und Auswahl kommen über `apply(colors:selection:)`.
@MainActor
final class MuscleBodyScene {
    let scene = SCNScene()
    /// Dreht sich um die senkrechte Achse durch die Körpermitte.
    let pivot = SCNNode()
    /// Kamera; Zoomen verengt ihr Sichtfeld, Verschieben bewegt sie seitlich (`BodyZoom`).
    let cameraNode = SCNNode()

    private var materials: [MuscleGroup: SCNMaterial] = [:]

    /// Farbe von Haut, Kopf, Händen und Füßen: neutrales Grau, damit Gelenke und Hände
    /// nicht wie dunkle Lücken wirken.
    static let skinColor = UIColor(red: 0.345, green: 0.361, blue: 0.404, alpha: 1)

    /// Anteil Hautfarbe, der in jede Muskelfarbe gemischt wird: dämpft grelle Statusfarben.
    private static let skinBlend: CGFloat = 0.3
    /// Bei einer Auswahl treten die übrigen Muskeln stärker zurück.
    private static let unselectedBlend: CGFloat = 0.7

    /// Sichtfeld der Kamera ohne Zoom (Grad, senkrecht).
    static let fieldOfView: CGFloat = 22
    /// Abstand so, dass der ganze Körper mit etwas Rand ins Bild passt.
    static let cameraDistance = (BodyModel.height / 2 + 0.08) / tan(Float(fieldOfView / 2) * .pi / 180)

    init(model: BodyModel) {
        scene.background.contents = UIColor.clear
        scene.rootNode.addChildNode(pivot)

        let body = SCNNode()
        body.position = SCNVector3(0, -BodyModel.height / 2, 0)
        pivot.addChildNode(body)
        for part in model.parts {
            let material = Self.material(color: part.muscle == nil ? Self.skinColor : .gray)
            let node = SCNNode(geometry: Self.geometry(for: part, material: material))
            node.name = part.name
            body.addChildNode(node)
            if let muscle = part.muscle {
                materials[muscle] = material
            }
        }
        addCamera()
        addLights()
    }

    /// Färbt die Muskelgruppen. Ist eine ausgewählt, leuchtet sie leicht auf und die übrigen
    /// treten zurück; der Wechsel wird kurz überblendet.
    func apply(colors: [MuscleGroup: UIColor], selection: MuscleGroup?) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.25
        for (muscle, material) in materials {
            let isDimmed = selection != nil && muscle != selection
            let color = (colors[muscle] ?? .gray).mixed(with: Self.skinColor, by: isDimmed ? Self.unselectedBlend : Self.skinBlend)
            material.diffuse.contents = color
            material.emission.contents = color
            material.emission.intensity = muscle == selection ? 0.35 : 0
        }
        SCNTransaction.commit()
    }

    /// Muskelgruppe unter einem Treffer, `nil` für Haut.
    static func muscle(at hit: SCNHitTestResult) -> MuscleGroup? {
        hit.node.name.flatMap(MuscleGroup.init(rawValue:))
    }

    // MARK: - Aufbau

    private static func geometry(for part: BodyModel.Part, material: SCNMaterial) -> SCNGeometry {
        let vertices = SCNGeometrySource(vertices: part.positions.map { SCNVector3($0.x, $0.y, $0.z) })
        let normals = SCNGeometrySource(normals: part.normals.map { SCNVector3($0.x, $0.y, $0.z) })
        let element = SCNGeometryElement(indices: part.indices, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: [vertices, normals], elements: [element])
        geometry.materials = [material]
        return geometry
    }

    private static func material(color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = color
        material.roughness.contents = 0.55
        material.metalness.contents = 0.0
        return material
    }

    private func addCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = Self.fieldOfView
        camera.zNear = 0.1
        camera.zFar = 20
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, Self.cameraDistance)
        scene.rootNode.addChildNode(cameraNode)
    }

    private func addLights() {
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 350
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        // Hauptlicht von oben rechts vorne, kühles Gegenlicht von hinten links für die Kontur.
        addDirectionalLight(intensity: 1_100, color: .white, from: SCNVector3(1.5, 2.5, 3))
        addDirectionalLight(intensity: 450, color: .white, from: SCNVector3(-2, 0.5, 2))
        addDirectionalLight(intensity: 900, color: UIColor(red: 0.55, green: 0.62, blue: 1, alpha: 1), from: SCNVector3(-2, 1.5, -2.5))
    }

    private func addDirectionalLight(intensity: CGFloat, color: UIColor, from position: SCNVector3) {
        let light = SCNLight()
        light.type = .directional
        light.intensity = intensity
        light.color = color
        let node = SCNNode()
        node.light = light
        node.position = position
        node.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(node)
    }
}

private extension UIColor {
    /// Mischt linear in Richtung `other`; `amount` 0 = unverändert, 1 = `other`.
    func mixed(with other: UIColor, by amount: CGFloat) -> UIColor {
        let share = min(max(amount, 0), 1)
        let mixed = zip(rgba, other.rgba).map { start, end in start + (end - start) * share }
        return UIColor(red: mixed[0], green: mixed[1], blue: mixed[2], alpha: mixed[3])
    }

    private var rgba: [CGFloat] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return [red, green, blue, alpha]
    }
}
