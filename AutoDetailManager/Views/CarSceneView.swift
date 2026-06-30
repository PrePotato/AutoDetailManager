import SwiftUI
import SceneKit

/// Displays the 3D car model. Each of the 7 mapped parts is tinted yellow when its
/// zone still needs a photo (for the selected stage) and green once covered. Tapping
/// a part reports its zone back so the caller can start photo capture.
struct CarSceneView: UIViewRepresentable {
    /// Zones already covered for the currently selected stage.
    let coveredZones: Set<CarZone>
    /// Called with the zone the user tapped (nil if they tapped empty space).
    let onTapZone: (CarZone) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onTapZone: onTapZone) }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.autoenablesDefaultLighting = true
        view.allowsCameraControl = true   // pinch to zoom, drag to rotate
        view.antialiasingMode = .multisampling2X

        let scene = loadScene()
        view.scene = scene
        context.coordinator.scene = scene

        // Tap gesture for selecting a part.
        let tap = UITapGestureRecognizer(target: context.coordinator,
                                         action: #selector(Coordinator.handleTap(_:)))
        view.addGestureRecognizer(tap)
        context.coordinator.scnView = view

        applyColors(to: scene)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        if let scene = uiView.scene { applyColors(to: scene) }
    }

    // MARK: - Scene loading

    private func loadScene() -> SCNScene {
        // The model was copied into the app bundle as CarModel.usdc.
        if let url = Bundle.main.url(forResource: "CarModel", withExtension: "usdc"),
           let scene = try? SCNScene(url: url, options: [.checkConsistency: true]) {
            normalizeCamera(scene)
            return scene
        }
        // Fallback empty scene so the app still runs if the model is missing.
        return SCNScene()
    }

    /// Frames the car: adds a camera looking at the model from a 3/4 angle.
    private func normalizeCamera(_ scene: SCNScene) {
        let root = scene.rootNode
        // Compute bounding box of the whole model to position the camera sensibly.
        let (minVec, maxVec) = root.boundingBox
        let center = SCNVector3((minVec.x + maxVec.x) / 2,
                                (minVec.y + maxVec.y) / 2,
                                (minVec.z + maxVec.z) / 2)
        let extent = max(maxVec.x - minVec.x, max(maxVec.y - minVec.y, maxVec.z - minVec.z))
        let dist = extent * 2.2 + 1

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(center.x + dist, center.y + dist * 0.6, center.z + dist)
        cameraNode.look(at: center)
        scene.rootNode.addChildNode(cameraNode)
    }

    // MARK: - Recoloring

    private func applyColors(to scene: SCNScene) {
        for zone in CarZone.modelZones {
            let covered = coveredZones.contains(zone)
            let tint: UIColor = covered
                ? UIColor.systemGreen.withAlphaComponent(0.9)
                : UIColor.systemYellow
            for nodeName in zone.modelNodeNames {
                if let node = scene.rootNode.childNode(withName: nodeName, recursively: true) {
                    tint(node: node, color: tint)
                }
            }
        }
    }

    private func tint(node: SCNNode, color: UIColor) {
        // Apply to this node's geometry and any child geometry.
        if let geometry = node.geometry {
            for material in geometry.materials {
                material.diffuse.contents = color
                material.emission.contents = color.withAlphaComponent(0.25)
            }
        }
        for child in node.childNodes { tint(node: child, color: color) }
    }

    // MARK: - Coordinator (tap handling)

    final class Coordinator: NSObject {
        let onTapZone: (CarZone) -> Void
        weak var scnView: SCNView?
        var scene: SCNScene?

        init(onTapZone: @escaping (CarZone) -> Void) { self.onTapZone = onTapZone }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = scnView else { return }
            let point = gesture.location(in: view)
            let hits = view.hitTest(point, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.closest.rawValue])
            guard let hit = hits.first else { return }

            // Walk up the node tree until we find a node whose name maps to a zone.
            var node: SCNNode? = hit.node
            while let current = node {
                if let name = current.name, let zone = CarZone.zone(forNodeName: name) {
                    onTapZone(zone)
                    return
                }
                node = current.parent
            }
        }
    }
}
