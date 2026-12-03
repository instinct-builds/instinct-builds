#if canImport(SceneKit)
import Foundation
import SceneKit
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

/// The figure scene used by the app viewport and by headless proof renders.
public func fkFigureScene(_ params: FKFigureParams) -> (scene: SCNScene, camera: SCNNode) {
    let scene = SCNScene()
    let built = fkBuildFigure(params)
    for part in built.parts {
        scene.rootNode.addChildNode(fkMeshNode(part.mesh, rgb: part.colorRGB, name: part.name))
    }

    let camera = SCNNode()
    camera.camera = SCNCamera()
    camera.camera?.fieldOfView = 32
    let h = CGFloat(params.heightMM)
    camera.position = SCNVector3(x: h * 1.5, y: h * 0.85, z: h * 1.9)
    camera.look(at: SCNVector3(0, Float(h) * 0.5, 0))
    scene.rootNode.addChildNode(camera)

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
    fill.position = SCNVector3(x: -h * 1.4, y: h * 1.2, z: -h * 1.2)
    scene.rootNode.addChildNode(fill)

    let ambient = SCNNode()
    ambient.light = SCNLight()
    ambient.light?.type = .ambient
    ambient.light?.intensity = 320
    ambient.light?.color = NSColor(calibratedWhite: 0.9, alpha: 1)
    scene.rootNode.addChildNode(ambient)

    scene.background.contents = NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.13, alpha: 1)
    return (scene, camera)
}
#endif
