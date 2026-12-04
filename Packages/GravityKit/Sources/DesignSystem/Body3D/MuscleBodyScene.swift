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

    private var materials: [MuscleGroup: SCNMaterial] = [:]

    /// Farbe von Haut, Kopf, Händen und Füßen.
    static let skinColor = UIColor(red: 0.20, green: 0.21, blue: 0.24, alpha: 1)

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

    /// Färbt die Muskelgruppen; die ausgewählte leuchtet leicht auf.
    func apply(colors: [MuscleGroup: UIColor], selection: MuscleGroup?) {
        for (muscle, material) in materials {
            let color = colors[muscle] ?? .gray
            material.diffuse.contents = color
            material.emission.contents = color
            material.emission.intensity = muscle == selection ? 0.4 : 0
        }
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
        camera.fieldOfView = 22
        camera.zNear = 0.1
        camera.zFar = 20
        let node = SCNNode()
        node.camera = camera
        // Abstand so, dass der ganze Körper mit etwas Rand ins Bild passt.
        let distance = (BodyModel.height / 2 + 0.08) / tan(Float(camera.fieldOfView / 2) * .pi / 180)
        node.position = SCNVector3(0, 0, distance)
        scene.rootNode.addChildNode(node)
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
