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
    for row in 0..<(rows - 1) {
        let r0 = abs(profile[row].x) < 1e-6
        let r1 = abs(profile[row + 1].x) < 1e-6
        for s in 0..<segments {
            if r0 && !r1 {
                mesh.indices += [idx(s, row), idx(s, row + 1), idx(s + 1, row + 1)]
            } else if r1 && !r0 {
                mesh.indices += [idx(s, row), idx(s + 1, row), idx(s, row + 1)]
            } else if !r0 && !r1 {
                mesh.indices += [idx(s, row), idx(s + 1, row), idx(s + 1, row + 1)]
                mesh.indices += [idx(s, row), idx(s + 1, row + 1), idx(s, row + 1)]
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
