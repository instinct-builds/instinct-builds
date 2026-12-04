#if os(macOS)
import AppKit
import Metal
import SceneKit
import ForgekitCore
import ForgekitScene

/// Lazily renders one small preview per catalog part with an offscreen
/// SceneKit renderer. Results are cached for the session.
final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private var cache: [String: NSImage] = [:]
    private let device = MTLCreateSystemDefaultDevice()

    func thumbnail(partID: String, slot: FKSlot) -> NSImage? {
        if let hit = cache[partID] { return hit }
        guard let device = device else { return nil }
        var params = FKFigureParams()
        params.setPart(partID, for: slot)
        let (scene, camera) = fkThumbnailScene(params, slot: slot)
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: 176, height: 176), antialiasingMode: .multisampling4X)
        cache[partID] = image
        return image
    }
}
#endif
