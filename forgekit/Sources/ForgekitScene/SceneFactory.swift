#if canImport(SceneKit)
import Foundation
import SceneKit
import simd
import ForgekitCore

/// SCNGeometry from an FKMesh with flat-averaged vertex normals.
public func fkMeshNode(_ mesh: FKMesh, rgb: [Float], name: String) -> SCNNode {
    var normals = [SCNVector3](repeating: SCNVector3(0, 0, 0), count: mesh.positions.count)
    for t in 0..<mesh.triangleCount {
        let n = mesh.faceNormal(t)
        for corner in 0..<3 {
            let i = Int(mesh.indices[t * 3 + corner])
            normals[i] = SCNVector3(normals[i].x + CGFloat(n.x), normals[i].y + CGFloat(n.y), normals[i].z + CGFloat(n.z))
        }
    }
    let verts = mesh.positions.map { SCNVector3($0.x, $0.y, $0.z) }
    let vsrc = SCNGeometrySource(vertices: verts)
    let nsrc = SCNGeometrySource(normals: normals)
    var idx = mesh.indices
    let data = Data(bytes: &idx, count: idx.count * MemoryLayout<UInt32>.size)
    let element = SCNGeometryElement(data: data,
                                     primitiveType: .triangles,
                                     primitiveCount: mesh.triangleCount,
                                     bytesPerIndex: MemoryLayout<UInt32>.size)
    let geo = SCNGeometry(sources: [vsrc, nsrc], elements: [element])
    let mat = SCNMaterial()
    mat.lightingModel = .physicallyBased
    mat.diffuse.contents = NSColor(calibratedRed: CGFloat(rgb.count > 0 ? rgb[0] : 0.8),
                                   green: CGFloat(rgb.count > 1 ? rgb[1] : 0.8),
                                   blue: CGFloat(rgb.count > 2 ? rgb[2] : 0.8),
                                   alpha: 1)
    mat.roughness.contents = NSNumber(value: 0.65)
    mat.metalness.contents = NSNumber(value: 0.05)
    mat.isDoubleSided = true
    geo.materials = [mat]
    let node = SCNNode(geometry: geo)
    node.name = name
    return node
}

private func fkAddLights(_ scene: SCNScene, size: CGFloat, center: SCNVector3) {
    let key = SCNNode()
    key.light = SCNLight()
    key.light?.type = .directional
    key.light?.intensity = 900
    key.light?.castsShadow = false
    key.eulerAngles = SCNVector3(-0.9, 0.7, 0)
    scene.rootNode.addChildNode(key)

    let fill = SCNNode()
    fill.light = SCNLight()
    fill.light?.type = .omni
    fill.light?.intensity = 220
    fill.position = SCNVector3(x: center.x - size * 1.4, y: center.y + size * 1.2, z: center.z - size * 1.2)
    scene.rootNode.addChildNode(fill)

    let ambient = SCNNode()
    ambient.light = SCNLight()
    ambient.light?.type = .ambient
    ambient.light?.intensity = 320
    ambient.light?.color = NSColor(calibratedWhite: 0.9, alpha: 1)
    scene.rootNode.addChildNode(ambient)

    scene.background.contents = NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.13, alpha: 1)
}

/// Camera framed on a bounding box.
public func fkFrameCamera(min lo: FKVec3, max hi: FKVec3, in scene: SCNScene) -> SCNNode {
    let center = (lo + hi) / 2
    let radius = max(simd_length(hi - lo) / 2, 1)
    let fov: Float = 32
    let dist = radius / sinf(fov * .pi / 360) * 1.05
    let dir = simd_normalize(FKVec3(0.55, 0.32, 0.77))
    let pos = center + dir * dist
    let camera = SCNNode()
    camera.camera = SCNCamera()
    camera.camera?.fieldOfView = CGFloat(fov)
    camera.camera?.zNear = Double(dist) * 0.02
    camera.camera?.zFar = Double(dist) * 8
    camera.position = SCNVector3(pos.x, pos.y, pos.z)
    camera.look(at: SCNVector3(center.x, center.y, center.z))
    scene.rootNode.addChildNode(camera)
    return camera
}

/// Camera for a wide contact sheet: looks from the front and a little above,
/// distance chosen from the box width, height and depth so it fills the frame.
public func fkFrameWide(min lo: FKVec3, max hi: FKVec3, in scene: SCNScene, aspect: Float) -> SCNNode {
    let center = (lo + hi) / 2
    let hx = (hi.x - lo.x) / 2, hy = (hi.y - lo.y) / 2, hz = (hi.z - lo.z) / 2
    let fov: Float = 30
    let t = tanf(fov * .pi / 360)
    let dir = simd_normalize(FKVec3(0.0, 0.42, 1.0))
    // Height seen at distance d is 2*d*t; width is that times aspect. Depth adds to the distance.
    let dist = max(hx / (t * aspect), (hy + hz * 0.45) / t) * 1.08 + hz
    let pos = center + dir * dist
    let camera = SCNNode()
    camera.camera = SCNCamera()
    camera.camera?.fieldOfView = CGFloat(fov)
    camera.camera?.zNear = Double(dist) * 0.02
    camera.camera?.zFar = Double(dist) * 8
    camera.position = SCNVector3(pos.x, pos.y, pos.z)
    camera.look(at: SCNVector3(center.x, center.y, center.z))
    scene.rootNode.addChildNode(camera)
    return camera
}

/// Adds a figure (offset in X, mm) and returns its bounding box.
@discardableResult
public func fkAddFigure(_ params: FKFigureParams, to scene: SCNScene, offsetX: Float = 0, offsetZ: Float = 0) -> (min: FKVec3, max: FKVec3)? {
    let built = fkBuildFigure(params)
    let container = SCNNode()
    container.name = "figure"
    container.position = SCNVector3(offsetX, 0, offsetZ)
    for part in built.parts {
        container.addChildNode(fkMeshNode(part.mesh, rgb: part.colorRGB, name: part.name))
    }
    scene.rootNode.addChildNode(container)
    guard let bb = built.merged.boundingBox else { return nil }
    return (bb.min + FKVec3(offsetX, 0, offsetZ), bb.max + FKVec3(offsetX, 0, offsetZ))
}

/// The figure scene used by headless proof renders.
public func fkFigureScene(_ params: FKFigureParams) -> (scene: SCNScene, camera: SCNNode) {
    let scene = SCNScene()
    let bb = fkAddFigure(params, to: scene) ?? (FKVec3(-20, 0, -20), FKVec3(20, 40, 20))
    let camera = fkFrameCamera(min: bb.min, max: bb.max, in: scene)
    fkAddLights(scene, size: CGFloat(params.heightMM), center: SCNVector3(0, params.heightMM / 2, 0))
    return (scene, camera)
}

/// Full project scene: the figure plus imported parts.
public func fkProjectScene(_ project: FKProject) -> (scene: SCNScene, camera: SCNNode) {
    let scene = SCNScene()
    var lo = FKVec3(-20, 0, -20), hi = FKVec3(20, 40, 20)
    if let bb = fkAddFigure(project.figure, to: scene) { lo = bb.min; hi = bb.max }
    for part in project.importedParts {
        let m = part.placedMesh
        scene.rootNode.addChildNode(fkMeshNode(m, rgb: part.colorRGB, name: "import-" + part.name))
        if let bb = m.boundingBox { lo = simd_min(lo, bb.min); hi = simd_max(hi, bb.max) }
    }
    let camera = fkFrameCamera(min: lo, max: hi, in: scene)
    fkAddLights(scene, size: CGFloat(simd_length(hi - lo) / 2), center: SCNVector3((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2))
    return (scene, camera)
}

/// A contact-sheet scene: figures laid out on a grid (mm spacing).
public func fkGalleryScene(_ list: [FKFigureParams], columns: Int, aspect: Float = 1.8) -> (scene: SCNScene, camera: SCNNode) {
    let scene = SCNScene()
    var lo = FKVec3(1e9, 1e9, 1e9), hi = FKVec3(-1e9, -1e9, -1e9)
    let spacing: Float = 40
    for (i, p) in list.enumerated() {
        let col = i % columns, row = i / columns
        if let bb = fkAddFigure(p, to: scene, offsetX: Float(col) * spacing, offsetZ: Float(-row) * spacing * 1.7) {
            lo = simd_min(lo, bb.min); hi = simd_max(hi, bb.max)
        }
    }
    let camera = fkFrameWide(min: lo, max: hi, in: scene, aspect: aspect)
    fkAddLights(scene, size: CGFloat(simd_length(hi - lo) / 2), center: SCNVector3((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2))
    return (scene, camera)
}
/// Thumbnail scene for a catalog slot: whole figure for body slots, close-up
/// for head and leg slots.
public func fkThumbnailScene(_ params: FKFigureParams, slot: FKSlot) -> (scene: SCNScene, camera: SCNNode) {
    let scene = SCNScene()
    // Head thumbnails show the head itself: no hair or headgear in the way.
    var params = params
    if slot == .head {
        if fkPart(id: "hair-none") != nil { params.setPart("hair-none", for: .hair) }
        if fkPart(id: "headgear-none") != nil { params.setPart("headgear-none", for: .headgear) }
    }
    // Held items read best on their own: frame the part pieces directly
    // instead of the whole figure with the item small in its hand.
    if slot == .mainHand || slot == .offHand, let def = fkPart(id: params.partID(for: slot)), !def.pieces.isEmpty {
        var plo = FKVec3(1e9, 1e9, 1e9), phi = FKVec3(-1e9, -1e9, -1e9)
        var any = false
        for pc in def.pieces {
            scene.rootNode.addChildNode(fkMeshNode(pc.mesh, rgb: params.color(for: pc.role), name: "thumb-piece"))
            if let bb = pc.mesh.boundingBox {
                any = true
                plo = simd_min(plo, bb.min)
                phi = simd_max(phi, bb.max)
            }
        }
        if any {
            let pad: Float = 1.5
            plo -= FKVec3(pad, pad, pad)
            phi += FKVec3(pad, pad, pad)
            let camera = fkFrameCamera(min: plo, max: phi, in: scene)
            fkAddLights(scene, size: CGFloat(simd_length(phi - plo) / 2), center: SCNVector3((plo.x + phi.x) / 2, (plo.y + phi.y) / 2, (plo.z + phi.z) / 2))
            return (scene, camera)
        }
    }
    let built = fkBuildFigureDetail(params)
    let container = SCNNode()
    container.name = "figure"
    for part in built.parts {
        container.addChildNode(fkMeshNode(part.mesh, rgb: part.colorRGB, name: part.name))
    }
    scene.rootNode.addChildNode(container)
    let bb = built.merged.boundingBox ?? (FKVec3(-20, 0, -20), FKVec3(20, 40, 20))
    let s = params.heightMM / 32
    var lo = bb.min, hi = bb.max
    switch slot {
    case .head:
        lo = FKVec3(-8 * s, 19 * s, -8 * s); hi = FKVec3(8 * s, 38 * s, 8 * s)
    case .hair, .headgear:
        lo = FKVec3(-8 * s, 22 * s, -8 * s); hi = FKVec3(8 * s, 38 * s, 8 * s)
    case .legwear:
        lo = FKVec3(-9 * s, 0, -8 * s); hi = FKVec3(9 * s, 18 * s, 8 * s)
    case .torso:
        lo = FKVec3(-13 * s, 8 * s, -8 * s); hi = FKVec3(13 * s, 26 * s, 8 * s)
    case .back:
        // Back items hide behind the torso from the front: show the figure's back.
        container.eulerAngles.y = .pi
        lo = FKVec3(-13 * s, 2 * s, -8 * s); hi = FKVec3(13 * s, 30 * s, 8 * s)
    case .mainHand, .offHand:
        // Only reachable for an empty slot (e.g. Empty hand): show the torso.
        lo = FKVec3(-13 * s, 8 * s, -8 * s); hi = FKVec3(13 * s, 26 * s, 8 * s)
    }

    let camera = fkFrameCamera(min: lo, max: hi, in: scene)
    fkAddLights(scene, size: CGFloat(simd_length(hi - lo) / 2), center: SCNVector3((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2))
    return (scene, camera)
}
#endif
