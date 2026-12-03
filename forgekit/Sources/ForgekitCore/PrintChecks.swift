import Foundation
import simd

public struct FKPrintReport {
    public var nonManifoldEdgeCount: Int = 0
    public var boundaryEdgeCount: Int = 0
    public var componentCount: Int = 0
    public var triangleCount: Int = 0
    public var boundingBox: (min: FKVec3, max: FKVec3)?
    public var isWatertight: Bool { nonManifoldEdgeCount == 0 && boundaryEdgeCount == 0 }
}

/// Slicer-grade sanity checks that run in CI on every exported mesh.
public func fkInspect(_ meshIn: FKMesh) -> FKPrintReport {
    let mesh = fkWelded(meshIn)
    var report = FKPrintReport()
    report.triangleCount = mesh.triangleCount
    report.boundingBox = mesh.boundingBox

    // Edge use counts: a closed manifold shell uses every undirected edge
    // exactly twice. Once = boundary hole; three or more = non-manifold.
    var edgeUse: [UInt64: Int] = [:]
    for t in 0..<mesh.triangleCount {
        let a = mesh.indices[t * 3], b = mesh.indices[t * 3 + 1], c = mesh.indices[t * 3 + 2]
        for (u, v) in [(a, b), (b, c), (c, a)] {
            let lo = min(u, v), hi = max(u, v)
            let key = UInt64(lo) << 32 | UInt64(hi)
            edgeUse[key, default: 0] += 1
        }
    }
    for (_, use) in edgeUse {
        if use == 1 { report.boundaryEdgeCount += 1 }
        else if use != 2 { report.nonManifoldEdgeCount += 1 }
    }

    // Connected components over face adjacency (union-find on vertices).
    var parent = [UInt32](0..<UInt32(mesh.positions.count))
    func root(_ x: UInt32) -> UInt32 {
        var r = x
        while parent[Int(r)] != r { r = parent[Int(r)] }
        return r
    }
    for t in 0..<mesh.triangleCount {
        let a = mesh.indices[t * 3], b = mesh.indices[t * 3 + 1], c = mesh.indices[t * 3 + 2]
        let ra = root(a)
        parent[Int(root(b))] = ra
        parent[Int(root(c))] = ra
    }
    var used = Set<UInt32>()
    for i in mesh.indices { used.insert(i) }
    report.componentCount = Set(used.map { root($0) }).count
    return report
}
