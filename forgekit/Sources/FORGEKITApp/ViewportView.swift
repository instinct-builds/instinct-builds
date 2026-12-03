#if os(macOS)
import SwiftUI
import SceneKit
import ForgekitCore
import ForgekitScene

/// SceneKit viewport: the real figure scene, orbit controls on.
struct ViewportView: NSViewRepresentable {
    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        let (scene, camera) = fkFigureScene(FKFigureParams())
        view.scene = scene
        view.pointOfView = camera
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.13, alpha: 1)
        return view
    }

    func updateNSView(_ nsView: SCNView, context: Context) {}
}
#endif
