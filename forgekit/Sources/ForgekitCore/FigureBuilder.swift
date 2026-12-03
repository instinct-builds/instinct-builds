import Foundation
import simd

public struct FKFigureParams: Codable, Equatable {
    /// Figure height in mm at 100% (feet to top of head, base excluded).
    public var heightMM: Float = 32
    /// Body width multiplier (0.8 slim ... 1.3 burly).
    public var build: Float = 1.0
    public var skinRGB: [Float] = [0.87, 0.70, 0.58]
    public var clothRGB: [Float] = [0.24, 0.30, 0.44]
    public var leatherRGB: [Float] = [0.38, 0.26, 0.16]
    public var baseRGB: [Float] = [0.16, 0.16, 0.18]
    public var poseName: String = "idle"
    public var targetHeightMM: Float = 32
    public init() {}
}

public struct FKFigurePart {
    public var name: String
    public var mesh: FKMesh
    public var colorRGB: [Float]
}

/// Builds the original low-poly FORGEKIT figure: every part is generated from
/// the primitives in this package. No third-party geometry anywhere.
public func fkBuildFigure(_ p: FKFigureParams) -> (parts: [FKFigurePart], merged: FKMesh) {
    let h = p.heightMM
    let w = p.build
    var parts: [FKFigurePart] = []

    // Round 25mm display base.
    var base = fkDisc(12.5 * (h / 32), 3 * (h / 32))
    base = base.transformed(fkTranslation(0, 1.5 * (h / 32), 0))
    parts.append(FKFigurePart(name: "base", mesh: base, colorRGB: p.baseRGB))

    let hipY = 3 * (h / 32) + 13 * (h / 32)   // top of the legs
    let legR = 2.1 * (h / 32) * w

    // Legs: tapered tubes from hip to the base top.
    for side in [-1, 1] as [Float] {
        var leg = fkTapered(legR * 0.75, legR, 13 * (h / 32))
        leg = leg.transformed(fkTranslation(side * 2.6 * (h / 32) * w, 3 * (h / 32) + 6.5 * (h / 32), 0))
        parts.append(FKFigurePart(name: side < 0 ? "leg-left" : "leg-right", mesh: leg, colorRGB: p.clothRGB))
    }

    // Torso: lathed profile, wider at the chest.
    let torsoH = 10 * (h / 32)
    let torsoProfile: [SIMD2<Float>] = [
        SIMD2<Float>(0, -torsoH / 2),
        SIMD2<Float>(3.0 * (h / 32) * w, -torsoH / 2),
        SIMD2<Float>(4.1 * (h / 32) * w, torsoH * 0.15),
        SIMD2<Float>(3.4 * (h / 32) * w, torsoH / 2),
        SIMD2<Float>(0, torsoH / 2),
    ]
    var torso = fkLathe(torsoProfile, segments: 20)
    torso = torso.transformed(fkTranslation(0, hipY + torsoH / 2, 0))
    parts.append(FKFigurePart(name: "torso", mesh: torso, colorRGB: p.clothRGB))

    // Arms: capsules angled outward from the shoulders.
    let armLen = 11 * (h / 32)
    let armR = 1.5 * (h / 32) * w
    for side in [-1, 1] as [Float] {
        var arm = fkCapsule(armLen, armR)
        let tilt = fkRotationZ(degrees: side * 12)
        var m = tilt
        m = fkTranslation(side * 4.6 * (h / 32) * w, hipY + torsoH - armLen / 2 - 0.5 * (h / 32), 0) * m
        arm = arm.transformed(m)
        parts.append(FKFigurePart(name: side < 0 ? "arm-left" : "arm-right", mesh: arm, colorRGB: p.clothRGB))
    }

    // Head.
    let headR = 3.1 * (h / 32)
    var head = fkSphere(headR)
    head = head.transformed(fkTranslation(0, hipY + torsoH + headR * 0.9, 0))
    parts.append(FKFigurePart(name: "head", mesh: head, colorRGB: p.skinRGB))

    var merged = FKMesh()
    for part in parts { merged.append(part.mesh) }
    return (parts, merged)
}
