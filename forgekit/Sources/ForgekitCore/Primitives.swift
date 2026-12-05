import Foundation
import simd

/// Lathe a 2D profile (radius, height) around the Y axis. Profiles starting or
/// ending at radius 0 produce shared pole vertices, so the result is a closed,
/// manifold shell.
public func fkLathe(_ profile: [SIMD2<Float>], segments: Int = 24) -> FKMesh {
    var mesh = FKMesh()
    let rows = profile.count
    guard rows >= 2, segments >= 3 else { return mesh }
    var table = [[UInt32]](repeating: [UInt32](repeating: 0, count: rows), count: segments)
    var pole: [Int: UInt32] = [:]
    for row in 0..<rows {
        let r = profile[row].x, y = profile[row].y
        if abs(r) < 1e-6 {
            pole[row] = UInt32(mesh.positions.count)
            mesh.positions.append(FKVec3(0, y, 0))
        } else {
            for s in 0..<segments {
                let th = Float(s) / Float(segments) * 2 * .pi
                table[s][row] = UInt32(mesh.positions.count)
                mesh.positions.append(FKVec3(r * cosf(th), y, r * sinf(th)))
            }
        }
    }
    func idx(_ s: Int, _ row: Int) -> UInt32 {
        if abs(profile[row].x) < 1e-6 { return pole[row]! }
        return table[(s % segments + segments) % segments][row]
    }
    // Winding verified against analytic volumes (frustum, cone, sphere):
    // bottom pole caps keep this order, side quads and top pole caps are
    // wound the opposite way round.
    for row in 0..<(rows - 1) {
        let r0 = abs(profile[row].x) < 1e-6
        let r1 = abs(profile[row + 1].x) < 1e-6
        for s in 0..<segments {
            if r0 && !r1 {
                mesh.indices += [idx(s, row), idx(s, row + 1), idx(s + 1, row + 1)]
            } else if r1 && !r0 {
                mesh.indices += [idx(s, row), idx(s, row + 1), idx(s + 1, row)]
            } else if !r0 && !r1 {
                mesh.indices += [idx(s, row), idx(s + 1, row + 1), idx(s + 1, row)]
                mesh.indices += [idx(s, row), idx(s, row + 1), idx(s + 1, row + 1)]
            }
        }
    }
    return mesh
}

/// Axis-aligned box centered on the origin.
public func fkBox(_ sx: Float, _ sy: Float, _ sz: Float) -> FKMesh {
    var m = FKMesh()
    let x = sx / 2, y = sy / 2, z = sz / 2
    m.positions = [
        FKVec3(-x, -y, -z), FKVec3(x, -y, -z), FKVec3(x, y, -z), FKVec3(-x, y, -z),
        FKVec3(-x, -y, z), FKVec3(x, -y, z), FKVec3(x, y, z), FKVec3(-x, y, z),
    ]
    m.indices = [
        0, 2, 1, 0, 3, 2, // back
        4, 5, 6, 4, 6, 7, // front
        0, 1, 5, 0, 5, 4, // bottom
        3, 7, 6, 3, 6, 2, // top
        1, 2, 6, 1, 6, 5, // right
        0, 4, 7, 0, 7, 3, // left
    ]
    return m
}

/// A flat closed panel: a polygon outline in the XY plane extruded through
/// `thickness` along Z. The outline order is normalized to counter-clockwise
/// so the faces wind outward. Used for wing membranes.
public func fkPanel(_ outline: [SIMD2<Float>], _ thickness: Float) -> FKMesh {
    var m = FKMesh()
    var pts = outline
    guard pts.count >= 3 else { return m }
    var area: Float = 0
    for i in 0..<pts.count {
        let a = pts[i], b = pts[(i + 1) % pts.count]
        area += a.x * b.y - b.x * a.y
    }
    if area < 0 { pts.reverse() }
    let n = pts.count
    var cx: Float = 0, cy: Float = 0
    for p in pts { cx += p.x; cy += p.y }
    cx /= Float(n); cy /= Float(n)
    let h = thickness / 2
    let vb = UInt32(n), cf = UInt32(2 * n), cb = UInt32(2 * n + 1)
    for p in pts { m.positions.append(FKVec3(p.x, p.y, h)) }
    for p in pts { m.positions.append(FKVec3(p.x, p.y, -h)) }
    m.positions.append(FKVec3(cx, cy, h))
    m.positions.append(FKVec3(cx, cy, -h))
    for i in 0..<n {
        let j = (i + 1) % n
        let fi = UInt32(i), fj = UInt32(j)
        let bi = vb + UInt32(i), bj = vb + UInt32(j)
        m.indices.append(contentsOf: [cf, fi, fj])     // front, +Z
        m.indices.append(contentsOf: [cb, bj, bi])     // back, -Z
        m.indices.append(contentsOf: [fi, bi, bj])     // wall
        m.indices.append(contentsOf: [fi, bj, fj])
    }
    return m
}

/// Sphere from a lathed semicircle profile.
public func fkSphere(_ radius: Float, segments: Int = 20, rings: Int = 14) -> FKMesh {
    var profile: [SIMD2<Float>] = [SIMD2<Float>(0, -radius)]
    for k in 1..<rings {
        let phi = -Float.pi / 2 + Float(k) / Float(rings) * .pi
        profile.append(SIMD2<Float>(radius * cosf(phi), radius * sinf(phi)))
    }
    profile.append(SIMD2<Float>(0, radius))
    return fkLathe(profile, segments: segments)
}

/// Closed disc / round base (r > 0, height h), centered on the origin.
public func fkDisc(_ radius: Float, _ height: Float, segments: Int = 28) -> FKMesh {
    let h = height / 2
    let profile: [SIMD2<Float>] = [
        SIMD2<Float>(0, -h), SIMD2<Float>(radius, -h),
        SIMD2<Float>(radius, h), SIMD2<Float>(0, h),
    ]
    return fkLathe(profile, segments: segments)
}

/// Capsule (tip to tip length L, radius r) built as one lathed profile, so the
/// shell is a single manifold surface.
public func fkCapsule(_ length: Float, _ radius: Float, segments: Int = 18) -> FKMesh {
    let r = min(radius, length / 2)
    let c = length / 2 - r
    var profile: [SIMD2<Float>] = [SIMD2<Float>(0, -length / 2)]
    let hemi = 6
    for k in 1...hemi {
        let phi = -Float.pi / 2 + Float(k) / Float(hemi + 1) * (.pi / 2)
        profile.append(SIMD2<Float>(r * cosf(phi), -c + r * sinf(phi)))
    }
    for k in 1...hemi {
        let phi = Float(k) / Float(hemi + 1) * (.pi / 2)
        profile.append(SIMD2<Float>(r * cosf(phi), c + r * sinf(phi)))
    }
    profile.append(SIMD2<Float>(0, length / 2))
    return fkLathe(profile, segments: segments)
}

/// Tapered tube (lathe between two radii), closed.
public func fkTapered(_ r0: Float, _ r1: Float, _ height: Float, segments: Int = 18) -> FKMesh {
    let h = height / 2
    let profile: [SIMD2<Float>] = [
        SIMD2<Float>(0, -h), SIMD2<Float>(r0, -h),
        SIMD2<Float>(r1, h), SIMD2<Float>(0, h),
    ]
    return fkLathe(profile, segments: segments)
}

/// Closed cone (base radius r at -h/2, apex at +h/2).
public func fkCone(_ radius: Float, _ height: Float, segments: Int = 14) -> FKMesh {
    let h = height / 2
    let profile: [SIMD2<Float>] = [
        SIMD2<Float>(0, -h), SIMD2<Float>(radius, -h), SIMD2<Float>(0, h),
    ]
    return fkLathe(profile, segments: segments)
}

/// Closed torus around the Y axis: ring radius R, tube radius r.
public func fkTorus(_ ringRadius: Float, _ tubeRadius: Float, segments: Int = 20, tubeSegments: Int = 8) -> FKMesh {
    var m = FKMesh()
    for i in 0..<segments {
        let u = Float(i) / Float(segments) * 2 * .pi
        for j in 0..<tubeSegments {
            let v = Float(j) / Float(tubeSegments) * 2 * .pi
            let rr = ringRadius + tubeRadius * cosf(v)
            m.positions.append(FKVec3(rr * cosf(u), tubeRadius * sinf(v), rr * sinf(u)))
        }
    }
    func idx(_ i: Int, _ j: Int) -> UInt32 {
        UInt32((i % segments) * tubeSegments + (j % tubeSegments))
    }
    for i in 0..<segments {
        for j in 0..<tubeSegments {
            m.indices += [idx(i, j), idx(i, j + 1), idx(i + 1, j)]
            m.indices += [idx(i + 1, j), idx(i, j + 1), idx(i + 1, j + 1)]
        }
    }
    return m
}

/// Signed volume (positive when triangle winding faces outward), summed
/// about the mesh's own bounding-box center to keep Float error small.
public func fkVolume(_ mesh: FKMesh) -> Float {
    guard let bb = mesh.boundingBox else { return 0 }
    let c = (bb.min + bb.max) / 2
    var v: Float = 0
    for t in 0..<mesh.triangleCount {
        let a = mesh.positions[Int(mesh.indices[t * 3])] - c
        let b = mesh.positions[Int(mesh.indices[t * 3 + 1])] - c
        let d = mesh.positions[Int(mesh.indices[t * 3 + 2])] - c
        v += simd_dot(a, simd_cross(b, d)) / 6
    }
    return v
}
