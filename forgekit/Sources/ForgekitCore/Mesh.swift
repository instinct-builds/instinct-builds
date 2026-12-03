import Foundation
import simd

public typealias FKVec3 = SIMD3<Float>

/// Original triangle mesh: the one geometry currency of FORGEKIT. Everything
/// bundled is generated from code in this package; nothing is copied from any
/// other product.
public struct FKMesh {
    public var positions: [FKVec3] = []
    /// Triangle corner indices, three per triangle.
    public var indices: [UInt32] = []

    public init() {}

    public var triangleCount: Int { indices.count / 3 }

    public mutating func append(_ other: FKMesh, transform: matrix_float4x4? = nil) {
        let base = UInt32(positions.count)
        if let t = transform {
            for p in other.positions { positions.append(fkApply(t, p)) }
        } else {
            positions.append(contentsOf: other.positions)
        }
        for i in other.indices { indices.append(base &+ i) }
    }

    public func transformed(_ t: matrix_float4x4) -> FKMesh {
        var copy = self
        for i in positions.indices { copy.positions[i] = fkApply(t, positions[i]) }
        return copy
    }

    public var boundingBox: (min: FKVec3, max: FKVec3)? {
        guard var lo = positions.first, var hi = positions.first else { return nil }
        for p in positions {
            lo = simd_min(lo, p)
            hi = simd_max(hi, p)
        }
        return (lo, hi)
    }

    public func faceNormal(_ tri: Int) -> FKVec3 {
        let a = positions[Int(indices[tri * 3])]
        let b = positions[Int(indices[tri * 3 + 1])]
        let c = positions[Int(indices[tri * 3 + 2])]
        let n = simd_cross(b - a, c - a)
        let len = simd_length(n)
        return len > 1e-12 ? n / len : FKVec3(0, 0, 0)
    }
}

// MARK: - Transforms (column-major simd matrices)

public func fkTranslation(_ x: Float, _ y: Float, _ z: Float) -> matrix_float4x4 {
    var m = matrix_identity_float4x4
    m.columns.3 = SIMD4<Float>(x, y, z, 1)
    return m
}

public func fkScale(_ s: Float) -> matrix_float4x4 { fkScale(s, s, s) }

public func fkScale(_ x: Float, _ y: Float, _ z: Float) -> matrix_float4x4 {
    var m = matrix_identity_float4x4
    m.columns.0 = SIMD4<Float>(x, 0, 0, 0)
    m.columns.1 = SIMD4<Float>(0, y, 0, 0)
    m.columns.2 = SIMD4<Float>(0, 0, z, 0)
    return m
}

public func fkRotationX(degrees d: Float) -> matrix_float4x4 {
    let r = d * .pi / 180, c = cosf(r), s = sinf(r)
    var m = matrix_identity_float4x4
    m.columns.1 = SIMD4<Float>(0, c, s, 0)
    m.columns.2 = SIMD4<Float>(0, -s, c, 0)
    return m
}

public func fkRotationY(degrees d: Float) -> matrix_float4x4 {
    let r = d * .pi / 180, c = cosf(r), s = sinf(r)
    var m = matrix_identity_float4x4
    m.columns.0 = SIMD4<Float>(c, 0, -s, 0)
    m.columns.2 = SIMD4<Float>(s, 0, c, 0)
    return m
}

public func fkRotationZ(degrees d: Float) -> matrix_float4x4 {
    let r = d * .pi / 180, c = cosf(r), s = sinf(r)
    var m = matrix_identity_float4x4
    m.columns.0 = SIMD4<Float>(c, s, 0, 0)
    m.columns.1 = SIMD4<Float>(-s, c, 0, 0)
    return m
}

public func fkApply(_ m: matrix_float4x4, _ p: FKVec3) -> FKVec3 {
    let v = m * SIMD4<Float>(p.x, p.y, p.z, 1)
    return FKVec3(v.x, v.y, v.z)
}
