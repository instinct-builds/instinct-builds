import Foundation
import simd

public struct FKFigureParams: Codable, Equatable {
    /// Figure height in mm at 100% (feet to top of head, base excluded).
    public var heightMM: Float = 32
    /// Body width multiplier (0.8 slim ... 1.3 burly).
    public var build: Float = 1.0
    public var skinRGB: [Float] = [0.87, 0.70, 0.58]
    public var clothRGB: [Float] = [0.42, 0.13, 0.15]
    public var leatherRGB: [Float] = [0.38, 0.26, 0.16]
    public var metalRGB: [Float] = [0.66, 0.68, 0.72]
    public var accentRGB: [Float] = [0.78, 0.60, 0.18]
    public var hairRGB: [Float] = [0.25, 0.16, 0.10]
    public var baseRGB: [Float] = [0.16, 0.16, 0.18]
    public var poseName: String = "idle"
    public var baseID: String = fkDefaultBaseID
    /// slot raw value -> part id. Missing slots use the defaults.
    public var parts: [String: String] = [:]
    public var targetHeightMM: Float = 32
    public init() {}

    enum CodingKeys: String, CodingKey {
        case heightMM, build, skinRGB, clothRGB, leatherRGB, metalRGB, accentRGB, hairRGB, baseRGB
        case poseName, baseID, parts, targetHeightMM
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = FKFigureParams()
        heightMM = try c.decodeIfPresent(Float.self, forKey: .heightMM) ?? d.heightMM
        build = try c.decodeIfPresent(Float.self, forKey: .build) ?? d.build
        skinRGB = try c.decodeIfPresent([Float].self, forKey: .skinRGB) ?? d.skinRGB
        clothRGB = try c.decodeIfPresent([Float].self, forKey: .clothRGB) ?? d.clothRGB
        leatherRGB = try c.decodeIfPresent([Float].self, forKey: .leatherRGB) ?? d.leatherRGB
        metalRGB = try c.decodeIfPresent([Float].self, forKey: .metalRGB) ?? d.metalRGB
        accentRGB = try c.decodeIfPresent([Float].self, forKey: .accentRGB) ?? d.accentRGB
        hairRGB = try c.decodeIfPresent([Float].self, forKey: .hairRGB) ?? d.hairRGB
        baseRGB = try c.decodeIfPresent([Float].self, forKey: .baseRGB) ?? d.baseRGB
        poseName = try c.decodeIfPresent(String.self, forKey: .poseName) ?? d.poseName
        baseID = try c.decodeIfPresent(String.self, forKey: .baseID) ?? d.baseID
        parts = try c.decodeIfPresent([String: String].self, forKey: .parts) ?? d.parts
        targetHeightMM = try c.decodeIfPresent(Float.self, forKey: .targetHeightMM) ?? d.targetHeightMM
    }

    public func partID(for slot: FKSlot) -> String {
        parts[slot.rawValue] ?? fkDefaultPartID(for: slot)
    }

    public mutating func setPart(_ id: String, for slot: FKSlot) {
        parts[slot.rawValue] = id
    }

    public func color(for role: FKRole) -> [Float] {
        switch role {
        case .skin: return skinRGB
        case .cloth: return clothRGB
        case .leather: return leatherRGB
        case .metal: return metalRGB
        case .accent: return accentRGB
        case .hair: return hairRGB
        case .eye: return [0.05, 0.05, 0.07]
        }
    }
}

public struct FKFigurePart {
    public var name: String
    public var mesh: FKMesh
    public var colorRGB: [Float]
}

private func poseRot(_ x: Float, _ y: Float, _ z: Float) -> matrix_float4x4 {
    fkRotationY(degrees: y) * fkRotationX(degrees: x) * fkRotationZ(degrees: z)
}

/// Forward kinematics: joint matrices (at the 32 mm design scale, hips at
/// the standing hip height) for a pose.
public func fkBoneMatrices(_ pose: FKPose, build w: Float) -> [FKBone: matrix_float4x4] {
    var m: [FKBone: matrix_float4x4] = [:]
    let hips = fkTranslation(0, 13, 0) * poseRot(0, pose.hipsYaw, pose.hipsRoll)
    m[.hips] = hips
    let chest = hips * poseRot(pose.chestPitch, pose.chestYaw, pose.chestRoll)
    m[.chest] = chest
    m[.head] = chest * fkTranslation(0, 10, 0) * poseRot(pose.headPitch, pose.headYaw, pose.headRoll)
    // Arms: rest abduction of 10 degrees, pose angles on top. Raising an arm
    // forward is a negative X rotation in this +Z-forward frame.
    for side in [-1, 1] as [Float] {
        let isL = side < 0
        let sh = isL ? pose.shoulderL : pose.shoulderR
        let el = isL ? pose.elbowL : pose.elbowR
        let shoulder = chest * fkTranslation(side * 4.6 * w, 9.2, 0) * poseRot(-sh.x, 0, side * (10 + sh.y))
        let elbow = shoulder * fkTranslation(0, -5.5, 0) * poseRot(-el, 0, 0)
        m[isL ? .upperArmL : .upperArmR] = shoulder
        m[isL ? .foreArmL : .foreArmR] = elbow
        let th = isL ? pose.thighL : pose.thighR
        let kn = isL ? pose.kneeL : pose.kneeR
        let thigh = hips * fkTranslation(side * 2.6 * w, 0, 0) * poseRot(-th.x, 0, side * th.y)
        let knee = thigh * fkTranslation(0, -6.5, 0) * poseRot(kn, 0, 0)
        m[isL ? .thighL : .thighR] = thigh
        m[isL ? .shinL : .shinR] = knee
    }
    return m
}

/// Body pieces that are always present (limbs and hands), per bone.
private func bodyPieces(_ w: Float) -> [FKPartPiece] {
    var out: [FKPartPiece] = []
    let legR = 2.1 * w
    let armR = 1.5 * w
    for side in 0..<2 {
        let upperArm = side == 0 ? FKBone.upperArmL : .upperArmR
        let foreArm = side == 0 ? FKBone.foreArmL : .foreArmR
        let thigh = side == 0 ? FKBone.thighL : .thighR
        let shin = side == 0 ? FKBone.shinL : .shinR
        out.append(FKPartPiece(bone: upperArm, mesh: fkCapsule(5.9, armR).transformed(fkTranslation(0, -2.75, 0)), role: .cloth))
        out.append(FKPartPiece(bone: foreArm, mesh: fkCapsule(5.9, armR * 0.92).transformed(fkTranslation(0, -2.75, 0)), role: .cloth))
        out.append(FKPartPiece(bone: foreArm, mesh: fkSphere(1.35, segments: 12, rings: 8).transformed(fkTranslation(0, -5.7, 0)), role: .skin))
        out.append(FKPartPiece(bone: thigh, mesh: fkTapered(legR * 0.8, legR, 6.8).transformed(fkTranslation(0, -3.25, 0)), role: .cloth))
        out.append(FKPartPiece(bone: shin, mesh: fkTapered(legR * 0.62, legR * 0.8, 6.8).transformed(fkTranslation(0, -3.25, 0)), role: .cloth))
        out.append(FKPartPiece(bone: shin, mesh: fkBox(2.6 * w, 1.6, 4.4).transformed(fkTranslation(0, -5.7, 0.9)), role: .leather))
    }
    return out
}

/// Builds the original low-poly FORGEKIT figure from the part catalog, a
/// skeleton pose and a base. Every part is generated from the primitives in
/// this package. No third-party geometry anywhere.
public func fkBuildFigure(_ p: FKFigureParams) -> (parts: [FKFigurePart], merged: FKMesh) {
    let d = fkBuildFigureDetail(p)
    return (d.parts, d.merged)
}

/// Same build, plus the world-space bounds of the pieces each slot added, so
/// thumbnails can frame a held item instead of the whole figure.
public func fkBuildFigureDetail(_ p: FKFigureParams) -> (parts: [FKFigurePart], merged: FKMesh, slotBounds: [FKSlot: (min: FKVec3, max: FKVec3)]) {
    let s = p.heightMM / 32
    let w = p.build
    let pose = fkPose(named: p.poseName)
    let bones = fkBoneMatrices(pose, build: w)
    let base = fkBase(id: p.baseID)

    var pieces = bodyPieces(w)
    var slotRanges: [(FKSlot, Range<Int>)] = []
    for slot in FKSlot.allCases {
        if let def = fkPart(id: p.partID(for: slot)) {
            let start = pieces.count
            pieces.append(contentsOf: def.pieces)
            slotRanges.append((slot, start..<pieces.count))
        }
    }

    var placed: [(String, FKMesh, FKRole)] = []
    var placedIndex: [Int] = []
    for (i, pc) in pieces.enumerated() {
        guard let bm = bones[pc.bone] else { continue }
        var local = pc.mesh
        // Clothing on the torso and legs follows the build slider.
        if w != 1, pc.bone == .chest || pc.bone == .hips || pc.bone == .thighL || pc.bone == .thighR || pc.bone == .shinL || pc.bone == .shinR {
            local = local.transformed(fkScale(w, 1, w))
        }
        placed.append(("\(pc.bone.rawValue)-\(i)", local.transformed(bm), pc.role))
        placedIndex.append(i)
    }

    // Ground the body on the base, then lift for airborne poses.
    var minY: Float = .greatestFiniteMagnitude
    for item in placed {
        if let bb = item.1.boundingBox { minY = min(minY, bb.min.y) }
    }
    if minY == .greatestFiniteMagnitude { minY = 0 }
    let dy = base.topY - minY + pose.lift
    let toWorld = fkScale(s) * fkTranslation(0, dy, 0)

    var parts: [FKFigurePart] = []
    parts.append(FKFigurePart(name: "base", mesh: base.mesh.transformed(fkScale(s)), colorRGB: p.baseRGB))
    for item in placed {
        parts.append(FKFigurePart(name: item.0, mesh: item.1.transformed(toWorld), colorRGB: p.color(for: item.2)))
    }
    var merged = FKMesh()
    for part in parts { merged.append(part.mesh) }

    // Per-slot world bounds: parts[0] is the base, so placed[j] is parts[j+1].
    var slotBounds: [FKSlot: (min: FKVec3, max: FKVec3)] = [:]
    for (slot, range) in slotRanges {
        var lo = FKVec3(1e9, 1e9, 1e9), hi = FKVec3(-1e9, -1e9, -1e9)
        var found = false
        for j in 0..<placed.count where range.contains(placedIndex[j]) {
            guard let bb = parts[j + 1].mesh.boundingBox else { continue }
            found = true
            lo = simd_min(lo, bb.min)
            hi = simd_max(hi, bb.max)
        }
        if found { slotBounds[slot] = (lo, hi) }
    }
    return (parts, merged, slotBounds)
}
