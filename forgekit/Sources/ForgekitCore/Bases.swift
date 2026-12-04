import Foundation
import simd

public struct FKBaseDef {
    public var id: String
    public var name: String
    public var mesh: FKMesh   // y from 0 up to topY
    public var topY: Float
    public var diameterMM: Float
}

private func lathBase(_ profile: [SIMD2<Float>], segments: Int) -> FKMesh {
    fkLathe(profile, segments: segments)
}

public func fkMakeBases() -> [FKBaseDef] {
    var out: [FKBaseDef] = []
    let diameters: [Float] = [20, 25, 28.5, 32, 40, 50]
    for d in diameters {
        let r = d / 2
        let label = d == Float(Int(d)) ? "\(Int(d))" : "\(d)"
        // Flat
        let flat = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(r, 0), SIMD2<Float>(r, 3), SIMD2<Float>(0, 3)], segments: 40)
        out.append(FKBaseDef(id: "base-round-\(label)-flat", name: "Round \(label) mm", mesh: flat, topY: 3, diameterMM: d))
        // Bevel
        let bev = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(r, 0), SIMD2<Float>(r, 1.4),
                            SIMD2<Float>(r - 1.2, 3), SIMD2<Float>(0, 3)], segments: 40)
        out.append(FKBaseDef(id: "base-round-\(label)-bevel", name: "Round \(label) mm beveled", mesh: bev, topY: 3, diameterMM: d))
        // Stepped
        let step = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(r, 0), SIMD2<Float>(r, 1.5),
                             SIMD2<Float>(r * 0.86, 1.5), SIMD2<Float>(r * 0.86, 3.2), SIMD2<Float>(0, 3.2)], segments: 40)
        out.append(FKBaseDef(id: "base-round-\(label)-stepped", name: "Round \(label) mm stepped", mesh: step, topY: 3.2, diameterMM: d))
    }
    // Hex and octagon plinths
    let hex = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(14, 0), SIMD2<Float>(14, 3), SIMD2<Float>(0, 3)], segments: 6)
    out.append(FKBaseDef(id: "base-hex-28", name: "Hex plinth", mesh: hex, topY: 3, diameterMM: 28))
    let octa = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(15, 0), SIMD2<Float>(15, 3), SIMD2<Float>(0, 3)], segments: 8)
    out.append(FKBaseDef(id: "base-octagon-30", name: "Octagon plinth", mesh: octa, topY: 3, diameterMM: 30))
    // Square plates
    for s in [20, 25, 40, 50] as [Float] {
        let plate = fkBox(s, 3, s).transformed(fkTranslation(0, 1.5, 0))
        out.append(FKBaseDef(id: "base-square-\(Int(s))", name: "Square \(Int(s)) mm", mesh: plate, topY: 3, diameterMM: s))
    }
    // Tall pedestal and a layered plinth
    let ped = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(13, 0), SIMD2<Float>(13, 2), SIMD2<Float>(8, 3),
                        SIMD2<Float>(8, 9), SIMD2<Float>(11, 10), SIMD2<Float>(11, 11), SIMD2<Float>(0, 11)], segments: 32)
    out.append(FKBaseDef(id: "base-pedestal", name: "Pedestal", mesh: ped, topY: 11, diameterMM: 26))
    let hill = lathBase([SIMD2<Float>(0, 0), SIMD2<Float>(16, 0), SIMD2<Float>(15, 2), SIMD2<Float>(11, 4), SIMD2<Float>(6, 5.5), SIMD2<Float>(0, 6)], segments: 36)
    out.append(FKBaseDef(id: "base-hill", name: "Grassy mound", mesh: hill, topY: 6, diameterMM: 32))
    return out
}

public let fkBaseCatalog: [FKBaseDef] = fkMakeBases()

public func fkBase(id: String) -> FKBaseDef {
    fkBaseCatalog.first { $0.id == id } ?? fkBaseCatalog[0]
}

public let fkDefaultBaseID = "base-round-25-flat"
