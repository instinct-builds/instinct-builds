import Foundation
import simd

public enum FKSTLError: Error {
    case truncated
    case malformed
}

/// Binary STL (little-endian) writer: 80-byte zero header, triangle count,
/// then 50 bytes per triangle (normal, 3 vertices, attribute).
public func fkBinarySTLData(_ mesh: FKMesh) -> Data {
    var out = Data()
    out.append(Data(count: 80))
    var count = UInt32(mesh.triangleCount)
    withUnsafeBytes(of: &count) { out.append(contentsOf: $0) }
    func f(_ x: Float) { var v = x; withUnsafeBytes(of: &v) { out.append(contentsOf: $0) } }
    for t in 0..<mesh.triangleCount {
        let n = mesh.faceNormal(t)
        f(n.x); f(n.y); f(n.z)
        for corner in 0..<3 {
            let p = mesh.positions[Int(mesh.indices[t * 3 + corner])]
            f(p.x); f(p.y); f(p.z)
        }
        var attr = UInt16(0)
        withUnsafeBytes(of: &attr) { out.append(contentsOf: $0) }
    }
    return out
}

public func fkWriteBinarySTL(_ mesh: FKMesh, to url: URL) throws {
    try fkBinarySTLData(mesh).write(to: url, options: .atomic)
}

/// Parse binary or ASCII STL into an FKMesh. Vertices are not welded: binary
/// STL carries duplicated corners, and callers that need connectivity should
/// weld first.
public func fkParseSTL(_ data: Data) throws -> FKMesh {
    if data.count >= 84 {
        let tri = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 80, as: UInt32.self) }
        if 84 + 50 * Int(tri) == data.count {
            var mesh = FKMesh()
            mesh.positions.reserveCapacity(Int(tri) * 3)
            for t in 0..<Int(tri) {
                let base = 84 + 50 * t + 12 // skip stored normal; recompute later
                for corner in 0..<3 {
                    let off = base + 12 * corner
                    let x = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: off, as: Float.self) }
                    let y = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: off + 4, as: Float.self) }
                    let z = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: off + 8, as: Float.self) }
                    mesh.positions.append(FKVec3(x, y, z))
                    mesh.indices.append(UInt32(t * 3 + corner))
                }
            }
            return mesh
        }
    }
    // ASCII fallback
    guard let text = String(data: data, encoding: .utf8) else { throw FKSTLError.malformed }
    var mesh = FKMesh()
    var corners: [FKVec3] = []
    for rawLine in text.split(whereSeparator: \.isNewline) {
        let parts = rawLine.trimmingCharacters(in: .whitespaces).split(separator: " ")
        if parts.count == 4, parts[0] == "vertex",
           let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) {
            corners.append(FKVec3(x, y, z))
            if corners.count == 3 {
                let base = UInt32(mesh.positions.count)
                mesh.positions.append(contentsOf: corners)
                mesh.indices += [base, base + 1, base + 2]
                corners.removeAll()
            }
        }
    }
    if mesh.triangleCount == 0 { throw FKSTLError.malformed }
    return mesh
}

private struct FKGridKey: Hashable {
    var x: Int
    var y: Int
    var z: Int
}

/// Weld vertices that land in the same epsilon grid cell, remapping indices.
public func fkWelded(_ mesh: FKMesh, epsilon: Float = 1e-5) -> FKMesh {
    var map: [FKGridKey: UInt32] = [:]
    var remap: [UInt32] = []
    remap.reserveCapacity(mesh.positions.count)
    var out = FKMesh()
    let inv = 1 / epsilon
    for p in mesh.positions {
        let key = FKGridKey(x: Int((p.x * inv).rounded()), y: Int((p.y * inv).rounded()), z: Int((p.z * inv).rounded()))
        if let existing = map[key] {
            remap.append(existing)
        } else {
            let idx = UInt32(out.positions.count)
            out.positions.append(p)
            map[key] = idx
            remap.append(idx)
        }
    }
    out.indices = mesh.indices.map { remap[Int($0)] }
    return out
}
