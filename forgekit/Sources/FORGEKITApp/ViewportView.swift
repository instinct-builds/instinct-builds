#if os(macOS)
import SwiftUI
import SceneKit
import ForgekitCore
import ForgekitScene

/// SceneKit viewport: orbit controls on, figure and imported parts redrawn
/// whenever the document changes (the camera node is kept).
struct ViewportView: NSViewRepresentable {
    @EnvironmentObject var model: DocumentModel

    final class Coordinator {
        var last: FKProject?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        let (scene, camera) = fkProjectScene(model.project)
        view.scene = scene
        view.pointOfView = camera
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.13, alpha: 1)
        context.coordinator.last = model.project
        return view
    }

    func updateNSView(_ view: SCNView, context: Context) {
        guard context.coordinator.last != model.project, let scene = view.scene else { return }
        context.coordinator.last = model.project
        for node in scene.rootNode.childNodes where node.name == "figure" || (node.name ?? "").hasPrefix("import-") {
            node.removeFromParentNode()
        }
        fkAddFigure(model.project.figure, to: scene)
        for part in model.project.importedParts {
            scene.rootNode.addChildNode(fkMeshNode(part.placedMesh, rgb: part.colorRGB, name: "import-" + part.name))
        }
    }
}
#endif
