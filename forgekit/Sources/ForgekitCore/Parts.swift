import Foundation
import simd

public enum FKSlot: String, CaseIterable, Codable {
    case head, hair, headgear, torso, legwear, mainHand, offHand, back
}

public enum FKRole: String, Codable {
    case skin, cloth, leather, metal, accent, hair, eye
}

public enum FKBone: String, CaseIterable, Codable {
    case hips, chest, head
    case upperArmL, upperArmR, foreArmL, foreArmR
    case thighL, thighR, shinL, shinR
}

/// One piece of a part, built in the local space of a bone (origin at the
/// bone's joint, +Y up, +Z facing forward), at the 32 mm design scale.
public struct FKPartPiece {
    public var bone: FKBone
    public var mesh: FKMesh
    public var role: FKRole
}

public struct FKPartDef {
    public var id: String
    public var slot: FKSlot
    public var name: String
    public var family: String
    public var pieces: [FKPartPiece]
}

private let identity4 = matrix_identity_float4x4

private func piece(_ bone: FKBone, _ mesh: FKMesh, _ role: FKRole, _ t: matrix_float4x4 = identity4) -> FKPartPiece {
    FKPartPiece(bone: bone, mesh: t == identity4 ? mesh : mesh.transformed(t), role: role)
}

private func roman(_ k: Int) -> String {
    let names = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
    return k < names.count ? names[k] : "\(k + 1)"
}

private func lerp(_ a: Float, _ b: Float, _ k: Int, _ n: Int) -> Float {
    n <= 1 ? a : a + (b - a) * Float(k) / Float(n - 1)
}

// MARK: - Heads

private func makeHeads() -> [FKPartDef] {
    let shapes: [(String, Float, Float, Float)] = [
        ("Round", 1.00, 1.00, 1.00), ("Long", 0.92, 1.18, 0.96), ("Broad", 1.14, 0.94, 1.04),
        ("Narrow", 0.86, 1.06, 0.92), ("Heavy", 1.18, 1.02, 1.10), ("Small", 0.88, 0.88, 0.88),
        ("Tall", 0.95, 1.28, 0.95), ("Stout", 1.08, 0.86, 1.08), ("Oval", 0.90, 1.12, 1.00),
        ("Square", 1.10, 1.00, 0.98), ("Flat", 1.06, 0.90, 0.94), ("Large", 1.12, 1.12, 1.12),
    ]
    var out: [FKPartDef] = []
    for (i, s) in shapes.enumerated() {
        let r: Float = 3.1
        let skull = fkSphere(r).transformed(fkTranslation(0, 2.8 * s.2, 0) * fkScale(s.1, s.2, s.3))
        let noseZ = r * s.3 * 0.98
        let nose = fkBox(0.7, 0.9, 0.8).transformed(fkTranslation(0, 2.6 * s.2, noseZ))
        let eyeY = 3.1 * s.2
        let eyeL = fkSphere(0.38, segments: 10, rings: 6).transformed(fkTranslation(-1.0 * s.1, eyeY, r * s.3 * 0.9))
        let eyeR = fkSphere(0.38, segments: 10, rings: 6).transformed(fkTranslation(1.0 * s.1, eyeY, r * s.3 * 0.9))
        let pcs = [
            piece(.head, skull, .skin), piece(.head, nose, .skin),
            piece(.head, eyeL, .eye), piece(.head, eyeR, .eye),
        ]
        out.append(FKPartDef(id: "head-\(i)", slot: .head, name: "\(s.0) head", family: "head", pieces: pcs))
    }
    // Fantasy folk: elves, orcs, goblins and bearded heads, all built from
    // the standard head with added pieces.
    func headPieces(_ sx: Float, _ sy: Float, _ sz: Float) -> [FKPartPiece] {
        let r: Float = 3.1
        let skull = fkSphere(r).transformed(fkTranslation(0, 2.8 * sy, 0) * fkScale(sx, sy, sz))
        let nose = fkBox(0.7, 0.9, 0.8).transformed(fkTranslation(0, 2.6 * sy, r * sz * 0.98))
        let eyeL = fkSphere(0.38, segments: 10, rings: 6).transformed(fkTranslation(-1.0 * sx, 3.1 * sy, r * sz * 0.9))
        let eyeR = fkSphere(0.38, segments: 10, rings: 6).transformed(fkTranslation(1.0 * sx, 3.1 * sy, r * sz * 0.9))
        return [piece(.head, skull, .skin), piece(.head, nose, .skin),
                piece(.head, eyeL, .eye), piece(.head, eyeR, .eye)]
    }
    func ear(_ side: Float, _ x: Float, _ len: Float, _ tilt: Float) -> FKMesh {
        fkCone(0.45, len).transformed(fkTranslation(side * x, 3.4, 0) * fkRotationZ(degrees: -side * tilt))
    }
    let elfShapes: [(Float, Float, Float)] = [(1.00, 1.00, 1.00), (0.92, 1.18, 0.96), (0.90, 1.12, 1.00)]
    for k in 0..<3 {
        let s = elfShapes[k]
        var pcs = headPieces(s.0, s.1, s.2)
        pcs.append(piece(.head, ear(-1, 3.1 * s.0, 2.6, 78), .skin))
        pcs.append(piece(.head, ear(1, 3.1 * s.0, 2.6, 78), .skin))
        out.append(FKPartDef(id: "head-elf-\(k)", slot: .head, name: "Elf \(roman(k))", family: "elf", pieces: pcs))
    }
    let orcShapes: [(Float, Float, Float)] = [(1.18, 1.02, 1.10), (1.10, 1.00, 0.98), (1.12, 1.12, 1.12)]
    for k in 0..<3 {
        let s = orcShapes[k]
        var pcs = headPieces(s.0, s.1, s.2)
        let jaw = fkBox(2.6, 1.2, 1.6).transformed(fkTranslation(0, 0.9, 2.2))
        let tuskL = fkCone(0.28, 1.2).transformed(fkTranslation(-0.9, 1.6, 3.2))
        let tuskR = fkCone(0.28, 1.2).transformed(fkTranslation(0.9, 1.6, 3.2))
        pcs.append(piece(.head, jaw, .skin))
        pcs.append(piece(.head, tuskL, .metal))
        pcs.append(piece(.head, tuskR, .metal))
        out.append(FKPartDef(id: "head-orc-\(k)", slot: .head, name: "Orc \(roman(k))", family: "orc", pieces: pcs))
    }
    let goblinShapes: [(Float, Float, Float)] = [(0.88, 0.88, 0.88), (0.86, 1.06, 0.92), (0.88, 0.95, 0.95)]
    for k in 0..<3 {
        let s = goblinShapes[k]
        var pcs = headPieces(s.0, s.1, s.2)
        let bigNose = fkBox(0.6, 0.7, 1.8).transformed(fkTranslation(0, 2.3 * s.1, 3.3 * s.2))
        pcs.append(piece(.head, bigNose, .skin))
        pcs.append(piece(.head, ear(-1, 3.0 * s.0, 2.8, 76), .skin))
        pcs.append(piece(.head, ear(1, 3.0 * s.0, 2.8, 76), .skin))
        out.append(FKPartDef(id: "head-goblin-\(k)", slot: .head, name: "Goblin \(roman(k))", family: "goblin", pieces: pcs))
    }
    let beardShapes: [(Float, Float, Float)] = [(1.00, 1.00, 1.00), (1.14, 0.94, 1.04), (0.90, 1.12, 1.00), (1.18, 1.02, 1.10)]
    for k in 0..<4 {
        let s = beardShapes[k]
        let len = lerp(1.8, 4.2, k, 4)
        var pcs = headPieces(s.0, s.1, s.2)
        let beard = fkTapered(0.5, 1.9, len, segments: 12).transformed(fkScale(1, 1, 0.6))
            .transformed(fkTranslation(0, 1.9 - len / 2, 2.3))
        let mous = fkBox(1.5, 0.35, 0.5).transformed(fkTranslation(0, 2.05, 3.0))
        pcs.append(piece(.head, beard, .hair))
        pcs.append(piece(.head, mous, .hair))
        out.append(FKPartDef(id: "head-beard-\(k)", slot: .head, name: "Bearded \(roman(k))", family: "beard", pieces: pcs))
    }
    return out
}

// MARK: - Hair

private func makeHair() -> [FKPartDef] {
    var out: [FKPartDef] = [FKPartDef(id: "hair-none", slot: .hair, name: "Bald", family: "none", pieces: [])]
    let sizes = 4
    for k in 0..<sizes {
        let f = lerp(1.0, 1.25, k, sizes)
        let name = roman(k)
        // Cropped cap
        let cap = fkSphere(3.3).transformed(fkTranslation(0, 3.7, -0.25) * fkScale(f * 0.98, 0.78 * f, f))
        out.append(FKPartDef(id: "hair-crop-\(k)", slot: .hair, name: "Crop \(name)", family: "crop",
                             pieces: [piece(.head, cap, .hair)]))
        // Long hair: cap plus a tapered fall behind the head
        let fall = fkTapered(1.2 * f, 3.0 * f, 6.0 + 1.5 * f).transformed(fkTranslation(0, 0.4, -2.7))
        let lockL = fkCapsule(4.0 + f, 0.8).transformed(fkTranslation(-3.1 * f, 1.2, 0.2))
        let lockR = fkCapsule(4.0 + f, 0.8).transformed(fkTranslation(3.1 * f, 1.2, 0.2))
        out.append(FKPartDef(id: "hair-long-\(k)", slot: .hair, name: "Long \(name)", family: "long",
                             pieces: [piece(.head, cap, .hair), piece(.head, fall, .hair),
                                      piece(.head, lockL, .hair), piece(.head, lockR, .hair)]))
        // Mohawk
        let strip = fkBox(0.9, 1.6 + 0.8 * f, 5.2 * f).transformed(fkTranslation(0, 6.0, -0.2))
        out.append(FKPartDef(id: "hair-mohawk-\(k)", slot: .hair, name: "Mohawk \(name)", family: "mohawk",
                             pieces: [piece(.head, strip, .hair)]))
        // Topknot bun
        let bun = fkSphere(1.2 * f, segments: 12, rings: 8).transformed(fkTranslation(0, 6.6, -0.6))
        out.append(FKPartDef(id: "hair-bun-\(k)", slot: .hair, name: "Topknot \(name)", family: "bun",
                             pieces: [piece(.head, cap, .hair), piece(.head, bun, .hair)]))
        // Ponytail
        let tail = fkCapsule(5.0 + 1.2 * f, 0.9 * f).transformed(fkRotationX(degrees: 25) * fkTranslation(0, 1.4, -4.0))
        out.append(FKPartDef(id: "hair-pony-\(k)", slot: .hair, name: "Ponytail \(name)", family: "ponytail",
                             pieces: [piece(.head, cap, .hair), piece(.head, tail, .hair)]))
        // Braid: cap plus a chain of beads down the back
        var braidPieces: [FKPartPiece] = [piece(.head, cap, .hair)]
        for j in 0..<5 {
            let bead = fkSphere(0.85 * f - 0.06 * Float(j), segments: 10, rings: 6)
                .transformed(fkTranslation(0, 2.6 - 1.5 * Float(j), -3.3 - 0.35 * Float(j)))
            braidPieces.append(piece(.head, bead, .hair))
        }
        out.append(FKPartDef(id: "hair-braid-\(k)", slot: .hair, name: "Braid \(name)", family: "braid", pieces: braidPieces))
        // Swept: cap with a heavy fringe over one brow
        let fringe = fkSphere(1.9 * f, segments: 12, rings: 8).transformed(fkTranslation(1.6, 4.6, 2.2) * fkScale(1.5, 0.7, 1.0))
        out.append(FKPartDef(id: "hair-swept-\(k)", slot: .hair, name: "Swept \(name)", family: "swept",
                             pieces: [piece(.head, cap, .hair), piece(.head, fringe, .hair)]))
        // Shaggy: two tufts over the cap
        let tuft = fkSphere(1.5 * f, segments: 10, rings: 6)
        let t1 = tuft.transformed(fkTranslation(-2.4 * f, 3.4, 1.8))
        let t2 = tuft.transformed(fkTranslation(2.4 * f, 3.4, 1.8))
        out.append(FKPartDef(id: "hair-shag-\(k)", slot: .hair, name: "Shaggy \(name)", family: "shaggy",
                             pieces: [piece(.head, cap, .hair), piece(.head, t1, .hair), piece(.head, t2, .hair)]))
        // Spiky: cap with a ring of short spikes tilted outward over the crown
        var spikyPieces: [FKPartPiece] = [piece(.head, cap, .hair)]
        for j in 0..<6 {
            let a = Float(j) / 6 * 2 * .pi
            let spike = fkCone(0.45 * f, 1.7 * f, segments: 6).transformed(
                fkTranslation(1.6 * f * sinf(a), 5.6, 1.6 * f * cosf(a))
                    * fkRotationX(degrees: 25 * cosf(a)) * fkRotationZ(degrees: -25 * sinf(a)))
            spikyPieces.append(piece(.head, spike, .hair))
        }
        out.append(FKPartDef(id: "hair-spiky-\(k)", slot: .hair, name: "Spiky \(name)", family: "spiky", pieces: spikyPieces))
    }
    return out
}

// MARK: - Headgear

private func makeHeadgear() -> [FKPartDef] {
    var out: [FKPartDef] = [FKPartDef(id: "headgear-none", slot: .headgear, name: "Bare head", family: "none", pieces: [])]
    let n = 6
    for k in 0..<n {
        let f = lerp(1.0, 1.3, k, n)
        let name = roman(k)
        // Helm
        let dome = fkSphere(3.45).transformed(fkTranslation(0, 3.3, 0) * fkScale(f * 0.96, 0.95 * f, f * 0.96))
        let bar = fkBox(0.6, 2.8, 0.5).transformed(fkTranslation(0, 2.6, 3.3 * f))
        out.append(FKPartDef(id: "headgear-helm-\(k)", slot: .headgear, name: "Helm \(name)", family: "helm",
                             pieces: [piece(.head, dome, .metal), piece(.head, bar, .metal)]))
        // Horned helm
        let horn = fkCone(0.6 * f, 3.2 * f)
        let hl = horn.transformed(fkTranslation(-3.6 * f, 5.4, 0) * fkRotationZ(degrees: 35))
        let hr = horn.transformed(fkTranslation(3.6 * f, 5.4, 0) * fkRotationZ(degrees: -35))
        out.append(FKPartDef(id: "headgear-horned-\(k)", slot: .headgear, name: "Horned helm \(name)", family: "horned",
                             pieces: [piece(.head, dome, .metal), piece(.head, hl, .accent), piece(.head, hr, .accent)]))
        // Crown
        let ring = fkTorus(2.7, 0.35 * f, segments: 20, tubeSegments: 6).transformed(fkTranslation(0, 5.0, 0))
        var pcs: [FKPartPiece] = [piece(.head, ring, .accent)]
        let spikes = 4 + k % 3
        for s in 0..<spikes {
            let a = Float(s) / Float(spikes) * 2 * .pi
            let spike = fkCone(0.45, 1.6 * f, segments: 8).transformed(fkTranslation(2.7 * cosf(a), 5.9, 2.7 * sinf(a)))
            pcs.append(piece(.head, spike, .accent))
        }
        out.append(FKPartDef(id: "headgear-crown-\(k)", slot: .headgear, name: "Crown \(name)", family: "crown", pieces: pcs))
        // Wizard hat
        let brim = fkDisc(4.6 * f, 0.4).transformed(fkTranslation(0, 4.9, 0))
        let coneH = 6.0 + 2.5 * f
        let cone = fkCone(3.0, coneH).transformed(fkTranslation(0, 4.9 + coneH / 2, 0) * fkRotationX(degrees: -8))
        out.append(FKPartDef(id: "headgear-wizard-\(k)", slot: .headgear, name: "Wizard hat \(name)", family: "wizard",
                             pieces: [piece(.head, brim, .cloth), piece(.head, cone, .cloth)]))
        // Hood
        let hood = fkSphere(3.7).transformed(fkTranslation(0, 3.0, -0.5) * fkScale(f * 1.0, 1.0 * f, f * 1.05))
        out.append(FKPartDef(id: "headgear-hood-\(k)", slot: .headgear, name: "Hood \(name)", family: "hood",
                             pieces: [piece(.head, hood, .cloth)]))
        // Circlet
        let circ = fkTorus(3.15 * (0.96 + 0.04 * f), 0.22 * f, segments: 20, tubeSegments: 6).transformed(fkTranslation(0, 4.1, 0))
        let gem = fkSphere(0.5 * f, segments: 8, rings: 6).transformed(fkTranslation(0, 4.1, 3.2))
        out.append(FKPartDef(id: "headgear-circlet-\(k)", slot: .headgear, name: "Circlet \(name)", family: "circlet",
                             pieces: [piece(.head, circ, .metal), piece(.head, gem, .accent)]))
        // Plumed helm: a helm with a fan of three tapered crest plumes.
        let plumeC = fkTapered(0.8 * f, 0.2, 4.0 * f).transformed(fkRotationX(degrees: -18)).transformed(fkTranslation(0, 6.6, -0.8))
        let plumeL = fkTapered(0.6 * f, 0.15, 3.2 * f).transformed(fkRotationX(degrees: -18) * fkRotationZ(degrees: 22)).transformed(fkTranslation(-0.7, 6.2, -0.9))
        let plumeR = fkTapered(0.6 * f, 0.15, 3.2 * f).transformed(fkRotationX(degrees: -18) * fkRotationZ(degrees: -22)).transformed(fkTranslation(0.7, 6.2, -0.9))
        out.append(FKPartDef(id: "headgear-plume-\(k)", slot: .headgear, name: "Plumed helm \(name)", family: "plume",
                             pieces: [piece(.head, dome, .metal), piece(.head, bar, .metal),
                                      piece(.head, plumeC, .accent), piece(.head, plumeL, .accent), piece(.head, plumeR, .accent)]))
    }
    return out
}

// MARK: - Torso

private func makeTorsos() -> [FKPartDef] {
    var out: [FKPartDef] = []
    let n = 5
    func body(_ bulk: Float, _ chestFactor: Float) -> FKMesh {
        let profile: [SIMD2<Float>] = [
            SIMD2<Float>(0, 0),
            SIMD2<Float>(3.0 * bulk, 0),
            SIMD2<Float>(3.2 * bulk, 3.0),
            SIMD2<Float>(4.1 * bulk * chestFactor, 7.3),
            SIMD2<Float>(3.4 * bulk, 10.0),
            SIMD2<Float>(0, 10.0),
        ]
        return fkLathe(profile, segments: 20)
    }
    for k in 0..<n {
        let bulk = lerp(0.94, 1.14, k, n)
        let name = roman(k)
        // Tunic: body plus a short skirt on the hips
        let skirtLen = lerp(2.0, 4.5, k, n)
        let skirt = fkTapered(4.2 * bulk, 3.1 * bulk, skirtLen).transformed(fkTranslation(0, -skirtLen / 2 + 0.2, 0))
        out.append(FKPartDef(id: "torso-tunic-\(k)", slot: .torso, name: "Tunic \(name)", family: "tunic",
                             pieces: [piece(.chest, body(bulk, 1.0), .cloth), piece(.hips, skirt, .cloth)]))
        // Robe: long skirt to the ankles
        let robeLen = lerp(8.0, 12.0, k, n)
        let robe = fkTapered(5.6 * bulk, 3.2 * bulk, robeLen).transformed(fkTranslation(0, -robeLen / 2 + 0.2, 0))
        let sash = fkDisc(3.5 * bulk, 0.9).transformed(fkTranslation(0, 1.0, 0))
        out.append(FKPartDef(id: "torso-robe-\(k)", slot: .torso, name: "Robe \(name)", family: "robe",
                             pieces: [piece(.chest, body(bulk, 0.95), .cloth), piece(.hips, robe, .cloth), piece(.chest, sash, .accent)]))
        // Plate: pauldrons, breastplate bulk, belt
        let pa = fkSphere(1.9 * bulk, segments: 14, rings: 8)
        let pl = pa.transformed(fkTranslation(-4.8 * bulk, 9.0, 0))
        let pr = pa.transformed(fkTranslation(4.8 * bulk, 9.0, 0))
        let belt = fkDisc(3.5 * bulk, 1.0).transformed(fkTranslation(0, 0.8, 0))
        out.append(FKPartDef(id: "torso-plate-\(k)", slot: .torso, name: "Plate \(name)", family: "plate",
                             pieces: [piece(.chest, body(bulk * 1.08, 1.12), .metal), piece(.chest, pl, .metal),
                                      piece(.chest, pr, .metal), piece(.chest, belt, .leather)]))
        // Leather vest with a belt
        out.append(FKPartDef(id: "torso-vest-\(k)", slot: .torso, name: "Vest \(name)", family: "vest",
                             pieces: [piece(.chest, body(bulk * 1.02, 1.0), .leather), piece(.chest, belt, .accent)]))
        // Mail: body plus a hem
        let hem = fkTapered(4.0 * bulk, 3.3 * bulk, 2.0 + 0.4 * Float(k)).transformed(fkTranslation(0, -0.8, 0))
        out.append(FKPartDef(id: "torso-mail-\(k)", slot: .torso, name: "Mail \(name)", family: "mail",
                             pieces: [piece(.chest, body(bulk * 1.05, 1.06), .metal), piece(.hips, hem, .metal)]))
        // Bare chest with a harness strap
        let strap = fkTorus(3.7 * bulk, 0.35, segments: 18, tubeSegments: 6)
            .transformed(fkTranslation(0, 6.0, 0) * fkRotationZ(degrees: 20 + 3 * Float(k)))
        out.append(FKPartDef(id: "torso-bare-\(k)", slot: .torso, name: "Bare chest \(name)", family: "bare",
                             pieces: [piece(.chest, body(bulk, 1.0), .skin), piece(.chest, strap, .leather)]))
        // Tabard: body with front and back cloth panels hanging from the shoulders
        let tw = 3.4 * bulk, th: Float = 6.5
        let tabOutline: [SIMD2<Float>] = [
            SIMD2(-tw / 2, 0), SIMD2(tw / 2, 0), SIMD2(tw / 2, -th),
            SIMD2(0, -th - 1.0), SIMD2(-tw / 2, -th),
        ]
        let tabFront = fkPanel(tabOutline, 0.14).transformed(fkTranslation(0, 7.8, 3.6 * bulk))
        let tabBack = fkPanel(tabOutline, 0.14).transformed(fkTranslation(0, 7.8, -3.6 * bulk))
        out.append(FKPartDef(id: "torso-tabard-\(k)", slot: .torso, name: "Tabard \(name)", family: "tabard",
                             pieces: [piece(.chest, body(bulk, 1.0), .cloth), piece(.chest, tabFront, .accent),
                                      piece(.chest, tabBack, .accent), piece(.chest, belt, .leather)]))
        // Spiked plate: plate armor with spikes on the pauldrons
        var spikePieces: [FKPartPiece] = [piece(.chest, body(bulk * 1.08, 1.12), .metal),
                                          piece(.chest, pl, .metal), piece(.chest, pr, .metal),
                                          piece(.chest, belt, .leather)]
        for side in [-1.0, 1.0] as [Float] {
            for j in 0..<3 {
                let dx = (Float(j) - 1) * 1.1
                let spike = fkCone(0.4, 1.8, segments: 6).transformed(
                    fkTranslation(side * (4.8 * bulk) + dx, 10.6, 0) * fkRotationZ(degrees: -12 * side))
                spikePieces.append(piece(.chest, spike, .accent))
            }
        }
        out.append(FKPartDef(id: "torso-spike-\(k)", slot: .torso, name: "Spiked plate \(name)", family: "spike",
                             pieces: spikePieces))
    }
    return out
}

// MARK: - Legwear

private func makeLegwear() -> [FKPartDef] {
    var out: [FKPartDef] = [FKPartDef(id: "legwear-none", slot: .legwear, name: "Plain legs", family: "none", pieces: [])]
    let n = 6
    for k in 0..<n {
        let name = roman(k)
        let hgt = lerp(2.5, 6.4, k, n)
        func shinPieces(_ role: FKRole, _ radius: Float, _ height: Float, foot: Bool) -> [FKPartPiece] {
            var p: [FKPartPiece] = []
            for bone in [FKBone.shinL, FKBone.shinR] {
                let tube = fkTapered(radius * 0.92, radius, height).transformed(fkTranslation(0, -6.5 + height / 2, 0))
                p.append(piece(bone, tube, role))
                if foot {
                    let toe = fkBox(radius * 1.9, 1.9, 4.9).transformed(fkTranslation(0, -5.6, 0.9))
                    p.append(piece(bone, toe, role))
                }
            }
            return p
        }
        out.append(FKPartDef(id: "legwear-boots-\(k)", slot: .legwear, name: "Boots \(name)", family: "boots",
                             pieces: shinPieces(.leather, 2.1, hgt, foot: true)))
        out.append(FKPartDef(id: "legwear-greaves-\(k)", slot: .legwear, name: "Greaves \(name)", family: "greaves",
                             pieces: shinPieces(.metal, 2.3, hgt, foot: true)))
        out.append(FKPartDef(id: "legwear-wraps-\(k)", slot: .legwear, name: "Wraps \(name)", family: "wraps",
                             pieces: shinPieces(.cloth, 1.9, hgt, foot: false)))
        var cuffs = shinPieces(.leather, 2.1, hgt * 0.6, foot: true)
        for bone in [FKBone.thighL, FKBone.thighR] {
            let thighPlate = fkTapered(2.0, 2.4, 2.0 + 0.5 * Float(k)).transformed(fkTranslation(0, -1.0, 0))
            cuffs.append(piece(bone, thighPlate, .accent))
        }
        out.append(FKPartDef(id: "legwear-cuffed-\(k)", slot: .legwear, name: "Cuffed boots \(name)", family: "cuffed", pieces: cuffs))
    }
    return out
}

// MARK: - Main hand

/// Frame for held items: origin at the hand, item built along +Y, rotated so
/// the item points forward when the arm hangs down.
private let heldFrame = fkTranslation(0, -5.6, 0) * fkRotationX(degrees: 90)

private func held(_ mesh: FKMesh, _ role: FKRole, _ bone: FKBone) -> FKPartPiece {
    piece(bone, mesh, role, heldFrame)
}

private func makeMainHand() -> [FKPartDef] {
    var out: [FKPartDef] = [FKPartDef(id: "mainhand-none", slot: .mainHand, name: "Empty hand", family: "none", pieces: [])]
    let n = 6
    let b = FKBone.foreArmR
    for k in 0..<n {
        let name = roman(k)
        let len = lerp(5.5, 11.0, k, n)
        let grip = fkCapsule(2.6, 0.45).transformed(fkTranslation(0, 0.4, 0))
        let pommel = fkSphere(0.65, segments: 10, rings: 6).transformed(fkTranslation(0, -1.0, 0))
        let guardBar = fkBox(3.2, 0.5, 0.7).transformed(fkTranslation(0, 1.9, 0))
        // Sword
        let blade = fkBox(0.7, len, 0.18).transformed(fkTranslation(0, 2.1 + len / 2, 0))
        let tip = fkCone(0.5, 1.2, segments: 4).transformed(fkTranslation(0, 2.1 + len + 0.6, 0) * fkScale(1, 1, 0.3))
        out.append(FKPartDef(id: "mainhand-sword-\(k)", slot: .mainHand, name: "Sword \(name)", family: "sword",
                             pieces: [held(grip, .leather, b), held(pommel, .metal, b), held(guardBar, .metal, b),
                                      held(blade, .metal, b), held(tip, .metal, b)]))
        // Dagger
        let dl = lerp(3.0, 5.0, k, n)
        let dblade = fkBox(0.55, dl, 0.15).transformed(fkTranslation(0, 1.9 + dl / 2, 0))
        let dguard = fkBox(1.8, 0.4, 0.5).transformed(fkTranslation(0, 1.7, 0))
        out.append(FKPartDef(id: "mainhand-dagger-\(k)", slot: .mainHand, name: "Dagger \(name)", family: "dagger",
                             pieces: [held(grip, .leather, b), held(pommel, .metal, b), held(dguard, .metal, b), held(dblade, .metal, b)]))
        // Axe
        let shaftL = lerp(6.0, 11.0, k, n)
        let shaft = fkCapsule(shaftL, 0.5).transformed(fkTranslation(0, shaftL / 2 - 1.0, 0))
        let headW = lerp(2.4, 4.4, k, n)
        let axeHead = fkBox(0.5, headW, 2.6).transformed(fkTranslation(0, shaftL - 2.2, 1.3))
        out.append(FKPartDef(id: "mainhand-axe-\(k)", slot: .mainHand, name: "Axe \(name)", family: "axe",
                             pieces: [held(shaft, .leather, b), held(axeHead, .metal, b)]))
        // Mace
        let mhead = fkSphere(lerp(1.1, 2.0, k, n), segments: 12, rings: 8).transformed(fkTranslation(0, shaftL - 0.8, 0))
        var mpcs = [held(shaft, .leather, b), held(mhead, .metal, b)]
        for s in 0..<4 {
            let a = Float(s) / 4 * 2 * .pi
            let spike = fkCone(0.35, 1.2, segments: 6).transformed(
                fkTranslation(1.6 * cosf(a), shaftL - 0.8, 1.6 * sinf(a)) * fkRotationZ(degrees: -90) * fkRotationX(degrees: 0))
            mpcs.append(held(spike, .metal, b))
        }
        out.append(FKPartDef(id: "mainhand-mace-\(k)", slot: .mainHand, name: "Mace \(name)", family: "mace", pieces: mpcs))
        // Spear
        let spL = lerp(10.0, 20.0, k, n)
        let spShaft = fkCapsule(spL, 0.4).transformed(fkTranslation(0, spL / 2 - 2.0, 0))
        let spTip = fkCone(0.9, 2.6, segments: 8).transformed(fkTranslation(0, spL - 2.0 + 1.0, 0))
        out.append(FKPartDef(id: "mainhand-spear-\(k)", slot: .mainHand, name: "Spear \(name)", family: "spear",
                             pieces: [held(spShaft, .leather, b), held(spTip, .metal, b)]))
        // Staff with orb
        let stL = lerp(10.0, 21.0, k, n)
        let stShaft = fkCapsule(stL, 0.5).transformed(fkTranslation(0, stL / 2 - 3.0, 0))
        let orb = fkSphere(lerp(0.9, 1.7, k, n), segments: 12, rings: 8).transformed(fkTranslation(0, stL - 2.8, 0))
        out.append(FKPartDef(id: "mainhand-staff-\(k)", slot: .mainHand, name: "Staff \(name)", family: "staff",
                             pieces: [held(stShaft, .leather, b), held(orb, .accent, b)]))
        // Wand
        let wl = lerp(3.5, 6.5, k, n)
        let wand = fkTapered(0.2, 0.4, wl).transformed(fkTranslation(0, wl / 2, 0))
        let wtip = fkSphere(0.35, segments: 8, rings: 6).transformed(fkTranslation(0, wl + 0.2, 0))
        out.append(FKPartDef(id: "mainhand-wand-\(k)", slot: .mainHand, name: "Wand \(name)", family: "wand",
                             pieces: [held(wand, .leather, b), held(wtip, .accent, b)]))
        // Warhammer
        let hm = fkBox(lerp(1.8, 3.0, k, n), 1.6, 1.6).transformed(fkTranslation(0, shaftL - 1.0, 0))
        out.append(FKPartDef(id: "mainhand-hammer-\(k)", slot: .mainHand, name: "Warhammer \(name)", family: "hammer",
                             pieces: [held(shaft, .leather, b), held(hm, .metal, b)]))
        // Rapier: a thin thrusting blade with a swept cup guard.
        let rl = lerp(6.5, 10.0, k, n)
        let rblade = fkBox(0.22, rl, 0.22).transformed(fkTranslation(0, 2.1 + rl / 2, 0))
        let rtip = fkCone(0.16, 0.9, segments: 6).transformed(fkTranslation(0, 2.1 + rl + 0.45, 0))
        let cup = fkSphere(1.0, segments: 12, rings: 8).transformed(fkScale(1, 0.45, 1)).transformed(fkTranslation(0, 2.0, 0))
        out.append(FKPartDef(id: "mainhand-rapier-\(k)", slot: .mainHand, name: "Rapier \(name)", family: "rapier",
                             pieces: [held(grip, .leather, b), held(pommel, .metal, b), held(cup, .metal, b),
                                      held(rblade, .metal, b), held(rtip, .metal, b)]))
        // Greatsword: long two-handed grip, wide blade, broad crossguard.
        let gl = lerp(9.0, 14.0, k, n)
        let ggrip = fkCapsule(3.6, 0.5).transformed(fkTranslation(0, 0.9, 0))
        let gguard = fkBox(4.4, 0.55, 0.8).transformed(fkTranslation(0, 2.7, 0))
        let gblade = fkBox(1.1, gl, 0.22).transformed(fkTranslation(0, 3.0 + gl / 2, 0))
        let gtip = fkCone(0.75, 1.6, segments: 4).transformed(fkTranslation(0, 3.0 + gl + 0.8, 0) * fkScale(1, 1, 0.3))
        out.append(FKPartDef(id: "mainhand-greatsword-\(k)", slot: .mainHand, name: "Greatsword \(name)", family: "greatsword",
                             pieces: [held(ggrip, .leather, b), held(pommel, .metal, b), held(gguard, .metal, b),
                                      held(gblade, .metal, b), held(gtip, .metal, b)]))
        // Scythe: a long shaft with a two-segment blade sweeping out near the top.
        let scL = lerp(9.0, 14.0, k, n)
        let scShaft = fkCapsule(scL, 0.4).transformed(fkTranslation(0, scL / 2 - 2.0, 0))
        let scBlade1 = fkTapered(0.5, 0.3, 3.2).transformed(fkRotationZ(degrees: -55)).transformed(fkTranslation(1.45, scL - 1.3, 0))
        let scBlade2 = fkTapered(0.3, 0.08, 3.0).transformed(fkRotationZ(degrees: -85)).transformed(fkTranslation(4.4, scL - 0.5, 0))
        out.append(FKPartDef(id: "mainhand-scythe-\(k)", slot: .mainHand, name: "Scythe \(name)", family: "scythe",
                             pieces: [held(scShaft, .leather, b), held(scBlade1, .metal, b), held(scBlade2, .metal, b)]))
    }
    for k in 0..<4 {
        let L = lerp(3.5, 5.5, k, 4)
        // Simple longbow: grip, two limbs and a string held just behind them.
        let grip = fkCapsule(2.2, 0.30)
        var limbs = fkTapered(0.26, 0.10, L).transformed(fkTranslation(0, 1.0 + L / 2, 0))
        limbs.append(fkTapered(0.10, 0.26, L).transformed(fkTranslation(0, -1.0 - L / 2, 0)))
        let tipY = 1.0 + L
        let string = fkBox(0.06, 2 * tipY, 0.06).transformed(fkTranslation(0, 0, -0.55))
        var con = fkBox(0.06, 0.06, 0.56).transformed(fkTranslation(0, tipY, -0.27))
        con.append(fkBox(0.06, 0.06, 0.56).transformed(fkTranslation(0, -tipY, -0.27)))
        out.append(FKPartDef(id: "mainhand-bow-\(k)", slot: .mainHand, name: "Longbow \(roman(k))", family: "bow",
                             pieces: [held(grip, .leather, b), held(limbs, .leather, b),
                                      held(string, .metal, b), held(con, .metal, b)]))
    }
    for k in 0..<4 {
        let L = lerp(4.0, 6.5, k, 4)
        let W = lerp(2.6, 4.2, k, 4)
        // Crossbow: stock, a horizontal prod at the front, and a string.
        let stock = fkBox(0.5, L, 0.6).transformed(fkTranslation(0, L / 2 - 1.2, 0))
        let prodR = fkTapered(0.20, 0.08, W).transformed(fkRotationZ(degrees: -90)).transformed(fkTranslation(W / 2, L - 1.4, 0))
        let prodL = fkTapered(0.20, 0.08, W).transformed(fkRotationZ(degrees: 90)).transformed(fkTranslation(-W / 2, L - 1.4, 0))
        let string = fkBox(2 * W * 0.92, 0.05, 0.05).transformed(fkTranslation(0, L - 1.4, -0.5))
        out.append(FKPartDef(id: "mainhand-xbow-\(k)", slot: .mainHand, name: "Crossbow \(roman(k))", family: "xbow",
                             pieces: [held(stock, .leather, b), held(prodR, .metal, b),
                                      held(prodL, .metal, b), held(string, .metal, b)]))
    }
    return out
}

// MARK: - Off hand

private func makeOffHand() -> [FKPartDef] {
    var out: [FKPartDef] = [FKPartDef(id: "offhand-none", slot: .offHand, name: "Empty hand", family: "none", pieces: [])]
    let b = FKBone.foreArmL
    // Shields sit on the outside of the left forearm: disc axis along X.
    let faceOut = fkTranslation(-2.3, -3.0, 0) * fkRotationZ(degrees: 90)
    for k in 0..<6 {
        let r = lerp(2.8, 6.0, k, 6)
        let disc = fkDisc(r, 0.7, segments: 24)
        let boss = fkSphere(r * 0.28, segments: 10, rings: 6).transformed(fkTranslation(0, 0.5, 0))
        let rim = fkTorus(r, 0.28, segments: 28, tubeSegments: 8)
        out.append(FKPartDef(id: "offhand-round-\(k)", slot: .offHand, name: "Round shield \(roman(k))", family: "round",
                             pieces: [piece(b, disc, .leather, faceOut), piece(b, boss, .metal, faceOut),
                                      piece(b, rim, .metal, faceOut)]))
    }
    for k in 0..<6 {
        let w = lerp(2.2, 3.4, k, 6)
        let h = lerp(4.5, 8.5, k, 6)
        let kite = fkTapered(0.4, w, h, segments: 4).transformed(
            fkTranslation(-2.4, -3.2, 0) * fkScale(0.25, 1, 1) * fkRotationY(degrees: 45))
        let boss = fkSphere(0.6, segments: 10, rings: 6).transformed(fkTranslation(-2.7, -2.4, 0))
        out.append(FKPartDef(id: "offhand-kite-\(k)", slot: .offHand, name: "Kite shield \(roman(k))", family: "kite",
                             pieces: [piece(b, kite, .metal), piece(b, boss, .accent)]))
    }
    for k in 0..<4 {
        let r = lerp(1.6, 2.6, k, 4)
        let disc = fkDisc(r, 0.5, segments: 20)
        let spike = fkCone(r * 0.25, r * 0.7, segments: 8).transformed(fkTranslation(0, 0.6, 0))
        out.append(FKPartDef(id: "offhand-buckler-\(k)", slot: .offHand, name: "Buckler \(roman(k))", family: "buckler",
                             pieces: [piece(b, disc, .metal, faceOut), piece(b, spike, .accent, faceOut)]))
    }
    for k in 0..<4 {
        let s = lerp(0.9, 1.4, k, 4)
        let book = fkBox(2.8 * s, 0.9 * s, 3.8 * s)
        let spine = fkBox(0.4 * s, 1.0 * s, 3.9 * s).transformed(fkTranslation(-1.4 * s, 0, 0))
        let f = fkTranslation(0, -5.3, 0.8)
        out.append(FKPartDef(id: "offhand-tome-\(k)", slot: .offHand, name: "Tome \(roman(k))", family: "tome",
                             pieces: [piece(b, book, .cloth, f), piece(b, spine, .accent, f)]))
    }
    for k in 0..<2 {
        let sh = lerp(5.0, 8.0, k, 2)
        let stick = fkCapsule(sh, 0.45).transformed(fkTranslation(0, sh / 2 - 1.0, 0))
        let flame = fkCone(0.9, 2.2, segments: 8).transformed(fkTranslation(0, sh + 0.3, 0))
        let hb = FKBone.foreArmL
        out.append(FKPartDef(id: "offhand-torch-\(k)", slot: .offHand, name: "Torch \(roman(k))", family: "torch",
                             pieces: [piece(hb, stick, .leather, heldFrame), piece(hb, flame, .accent, heldFrame)]))
    }
    for k in 0..<2 {
        let r = lerp(1.2, 1.8, k, 2)
        let orb = fkSphere(r, segments: 14, rings: 10).transformed(fkTranslation(0, -5.9, 0.4))
        let ring = fkTorus(r * 1.25, 0.15, segments: 16, tubeSegments: 6).transformed(fkTranslation(0, -5.9, 0.4) * fkRotationX(degrees: 70))
        out.append(FKPartDef(id: "offhand-orb-\(k)", slot: .offHand, name: "Orb \(roman(k))", family: "orb",
                             pieces: [piece(b, orb, .accent), piece(b, ring, .metal)]))
    }
    for k in 0..<4 {
        let w = lerp(2.6, 3.8, k, 4)
        let h = lerp(5.5, 8.5, k, 4)
        let c: Float = 0.5
        // Tower shield: a tall panel with chamfered corners and a boss.
        let outline: [SIMD2<Float>] = [
            SIMD2(-w / 2 + c, -h / 2), SIMD2(w / 2 - c, -h / 2),
            SIMD2(w / 2, -h / 2 + c), SIMD2(w / 2, h / 2 - c),
            SIMD2(w / 2 - c, h / 2), SIMD2(-w / 2 + c, h / 2),
            SIMD2(-w / 2, h / 2 - c), SIMD2(-w / 2, -h / 2 + c),
        ]
        let face = fkPanel(outline, 0.35)
        let mount = fkTranslation(-2.4, -3.0, 0) * fkRotationY(degrees: -90)
        let boss = fkSphere(0.6, segments: 10, rings: 6).transformed(fkTranslation(-2.65, -3.0, 0))
        out.append(FKPartDef(id: "offhand-tower-\(k)", slot: .offHand, name: "Tower shield \(roman(k))", family: "tower",
                             pieces: [piece(b, face, .metal, mount), piece(b, boss, .accent)]))
    }
    for k in 0..<3 {
        let s = lerp(0.85, 1.25, k, 3)
        // Lute: a lathed teardrop body, neck and headstock, held angled.
        let body = fkLathe([SIMD2(0.0, 0.0), SIMD2(1.1, 0.3), SIMD2(1.5, 1.1), SIMD2(1.2, 2.0), SIMD2(0.5, 2.6), SIMD2(0.0, 2.8)], segments: 16)
            .transformed(fkScale(s, s, s * 0.55))
        let neck = fkBox(0.45 * s, 3.0 * s, 0.35 * s).transformed(fkTranslation(0, 4.1 * s, 0))
        let stock = fkBox(0.5 * s, 1.0 * s, 0.4 * s).transformed(fkTranslation(0, 6.05 * s, 0) * fkRotationZ(degrees: -18))
        let f = fkTranslation(0, -5.6, 0.9) * fkRotationZ(degrees: -30)
        out.append(FKPartDef(id: "offhand-lute-\(k)", slot: .offHand, name: "Lute \(roman(k))", family: "lute",
                             pieces: [piece(b, body, .leather, f), piece(b, neck, .leather, f), piece(b, stock, .accent, f)]))
    }
    return out
}

// MARK: - Back

private func makeBack() -> [FKPartDef] {
    var out: [FKPartDef] = [FKPartDef(id: "back-none", slot: .back, name: "Nothing", family: "none", pieces: [])]
    for k in 0..<6 {
        let len = lerp(5.0, 16.0, k, 6)
        let upperLen = len * 0.45, lowerLen = len * 0.55
        // Three stacked panels that widen and flare away from the back.
        let upper = fkTapered(3.0 + 0.2 * Float(k), 4.0, upperLen).transformed(fkScale(1.0, 1.0, 0.16))
            .transformed(fkTranslation(0, 9.0 - upperLen / 2, -3.5))
        let lower = fkTapered(4.0, 5.4 + 0.25 * Float(k), lowerLen).transformed(fkScale(1.0, 1.0, 0.16))
            .transformed(fkRotationX(degrees: -7) * fkTranslation(0, 9.0 - upperLen - lowerLen / 2, -3.7))
        let collar = fkTorus(3.1, 0.55, segments: 18, tubeSegments: 6).transformed(fkTranslation(0, 10.0, -0.2))
        let clasp = fkSphere(0.55, segments: 10, rings: 6).transformed(fkTranslation(0, 9.6, 2.9))
        out.append(FKPartDef(id: "back-cloak-\(k)", slot: .back, name: "Cloak \(roman(k))", family: "cloak",
                             pieces: [piece(.chest, upper, .cloth), piece(.chest, lower, .cloth),
                                      piece(.chest, collar, .leather), piece(.chest, clasp, .accent)]))
    }
    for k in 0..<4 {
        let l = lerp(7.0, 10.0, k, 4)
        let q = fkCapsule(l, 1.3).transformed(fkTranslation(0, 5.5, -3.6) * fkRotationZ(degrees: 18))
        var pcs = [piece(.chest, q, .leather)]
        for s in 0..<3 {
            let arrow = fkCone(0.35, 2.0, segments: 6).transformed(fkTranslation(Float(s - 1) * 0.5 + 0.9, 10.3 + Float(s) * 0.2, -3.6) * fkRotationZ(degrees: 18))
            pcs.append(piece(.chest, arrow, .accent))
        }
        out.append(FKPartDef(id: "back-quiver-\(k)", slot: .back, name: "Quiver \(roman(k))", family: "quiver", pieces: pcs))
    }
    for k in 0..<4 {
        let s = lerp(0.9, 1.5, k, 4)
        let pack = fkBox(5.0 * s, 6.0 * s, 2.6 * s).transformed(fkTranslation(0, 5.0, -4.0 - 0.6 * s))
        let roll = fkCapsule(5.6 * s, 0.9 * s).transformed(fkTranslation(0, 9.0 + 0.6 * s, -4.2) * fkRotationZ(degrees: 90))
        out.append(FKPartDef(id: "back-pack-\(k)", slot: .back, name: "Backpack \(roman(k))", family: "pack",
                             pieces: [piece(.chest, pack, .leather), piece(.chest, roll, .cloth)]))
    }
    for k in 0..<4 {
        let span = lerp(7.0, 14.0, k, 4)
        // Feathered wing: a fan of tapered blades from the shoulder blade.
        var wing = FKMesh()
        var bone = FKMesh()
        let n = 7
        for i in 0..<n {
            let fi = Float(i)
            let len = span * (1.0 - 0.07 * fi)
            let blade = fkTapered(1.5 + 0.1 * Float(k), 0.5, len).transformed(fkScale(1.0, 1.0, 0.18))
                .transformed(fkRotationZ(degrees: -90)).transformed(fkTranslation(len / 2, 0, 0))
            wing.append(blade, transform: fkRotationZ(degrees: 4 + 11.5 * fi) * fkTranslation(0, 0, 0.28 * fi))
        }
        bone.append(fkCapsule(span * 0.95, 0.38).transformed(fkRotationZ(degrees: -90)).transformed(fkTranslation(span * 0.47, 0, 0.05)), transform: fkRotationZ(degrees: 4))
        let right = wing.transformed(fkTranslation(1.4, 6.0, -3.6) * fkRotationY(degrees: 12))
        let left = wing.transformed(fkRotationY(degrees: 180)).transformed(fkTranslation(-1.4, 6.0, -3.6) * fkRotationY(degrees: -12))
        let rb = bone.transformed(fkTranslation(1.4, 6.0, -3.6) * fkRotationY(degrees: 12))
        let lb = bone.transformed(fkRotationY(degrees: 180)).transformed(fkTranslation(-1.4, 6.0, -3.6) * fkRotationY(degrees: -12))
        out.append(FKPartDef(id: "back-wings-\(k)", slot: .back, name: "Wings \(roman(k))", family: "wings",
                             pieces: [piece(.chest, right, .cloth), piece(.chest, left, .cloth), piece(.chest, rb, .accent), piece(.chest, lb, .accent)]))
    }
    for k in 0..<4 {
        let span = lerp(9.0, 17.0, k, 4)
        // Dragon wing: an arm and three finger struts with a thin scalloped
        // membrane stretched between them.
        let armLen = span * 0.40
        let hand = SIMD2<Float>(armLen * 0.79, armLen * 0.62)
        let fAng: [Float] = [8, -30, -66]
        let fLen: [Float] = [0.66, 0.62, 0.55]
        var tips: [SIMD2<Float>] = []
        for i in 0..<3 {
            let a = fAng[i] * .pi / 180
            tips.append(hand + span * fLen[i] * SIMD2<Float>(cosf(a), sinf(a)))
        }
        var outline: [SIMD2<Float>] = [SIMD2<Float>(0, 0), hand]
        for i in 0..<3 {
            outline.append(tips[i])
            if i < 2 {
                let mid = (tips[i] + tips[i + 1]) / 2
                outline.append(mid + (hand - mid) * 0.32)
            }
        }
        let tail = (tips[2] + SIMD2<Float>(0, 0)) / 2
        outline.append(tail + (hand - tail) * 0.20)
        let membrane = fkPanel(outline, 0.14)
        var struts = fkCapsule(armLen, 0.36).transformed(fkRotationZ(degrees: -52)).transformed(fkTranslation(hand.x / 2, hand.y / 2, 0))
        for i in 0..<3 {
            let a = fAng[i]
            let l = span * fLen[i]
            let mid = hand + SIMD2<Float>(cosf(a * .pi / 180), sinf(a * .pi / 180)) * (l / 2)
            struts.append(fkCapsule(l, 0.22).transformed(fkRotationZ(degrees: a - 90)).transformed(fkTranslation(mid.x, mid.y, 0)))
        }
        struts.append(fkCone(0.30, 1.4, segments: 8).transformed(fkRotationZ(degrees: -25)).transformed(fkTranslation(hand.x, hand.y + 0.5, 0)))
        let place = fkTranslation(1.4, 6.0, -3.6) * fkRotationY(degrees: 12)
        let placeL = fkTranslation(-1.4, 6.0, -3.6) * fkRotationY(degrees: -12)
        let mirror = fkRotationY(degrees: 180)
        out.append(FKPartDef(id: "back-memwing-\(k)", slot: .back, name: "Dragon wings \(roman(k))", family: "memwing",
                             pieces: [piece(.chest, membrane.transformed(place), .cloth),
                                      piece(.chest, membrane.transformed(mirror).transformed(placeL), .cloth),
                                      piece(.chest, struts.transformed(place), .leather),
                                      piece(.chest, struts.transformed(mirror).transformed(placeL), .leather)]))
    }
    for k in 0..<3 {
        let len = lerp(8.0, 15.0, k, 3)
        // Cloak with the hood resting on the shoulders.
        let upperLen = len * 0.45, lowerLen = len * 0.55
        let upper = fkTapered(3.2 + 0.2 * Float(k), 4.2, upperLen).transformed(fkScale(1.0, 1.0, 0.16))
            .transformed(fkTranslation(0, 9.0 - upperLen / 2, -3.6))
        let lower = fkTapered(4.2, 5.6 + 0.25 * Float(k), lowerLen).transformed(fkScale(1.0, 1.0, 0.16))
            .transformed(fkRotationX(degrees: -7) * fkTranslation(0, 9.0 - upperLen - lowerLen / 2, -3.8))
        let collar = fkTorus(3.2, 0.6, segments: 18, tubeSegments: 6).transformed(fkTranslation(0, 10.0, -0.4))
        let hood = fkSphere(1.8, segments: 14, rings: 10).transformed(fkScale(1.2, 0.75, 1.0)).transformed(fkTranslation(0, 10.7, -2.2))
        out.append(FKPartDef(id: "back-hoodcloak-\(k)", slot: .back, name: "Hooded cloak \(roman(k))", family: "hoodcloak",
                             pieces: [piece(.chest, upper, .cloth), piece(.chest, lower, .cloth),
                                      piece(.chest, collar, .leather), piece(.chest, hood, .cloth)]))
    }
    for k in 0..<3 {
        let w = lerp(3.0, 4.6, k, 3)
        let h = lerp(4.5, 7.0, k, 3)
        // Back banner: a pole with a crossbar and a swallowtail cloth panel.
        let pole = fkCapsule(14.0, 0.35).transformed(fkTranslation(0, 12.0, -3.9))
        let bar = fkCapsule(w + 1.2, 0.22).transformed(fkRotationZ(degrees: 90)).transformed(fkTranslation(0, 17.6, -3.9))
        let outline: [SIMD2<Float>] = [
            SIMD2(-w / 2, 0), SIMD2(w / 2, 0), SIMD2(w / 2, -h),
            SIMD2(0, -h * 0.68), SIMD2(-w / 2, -h),
        ]
        let cloth = fkPanel(outline, 0.12).transformed(fkTranslation(0, 17.4, -3.85))
        out.append(FKPartDef(id: "back-banner-\(k)", slot: .back, name: "Banner \(roman(k))", family: "banner",
                             pieces: [piece(.chest, pole, .leather), piece(.chest, bar, .metal), piece(.chest, cloth, .cloth)]))
    }
    for k in 0..<3 {
        let len = lerp(8.0, 15.0, k, 3)
        // Deep hood worn up over the head, with a short cape.
        let capeLen = len * 0.8
        let cape = fkTapered(3.4, 5.0 + 0.3 * Float(k), capeLen).transformed(fkScale(1.0, 1.0, 0.16))
            .transformed(fkTranslation(0, 8.6 - capeLen / 2, -3.6))
        let collar = fkTorus(3.3, 0.65, segments: 18, tubeSegments: 6).transformed(fkTranslation(0, 10.0, -0.3))
        let hoodUp = fkSphere(3.8, segments: 16, rings: 12).transformed(fkScale(1.0, 1.05, 1.05)).transformed(fkTranslation(0, 3.7, -0.9))
        out.append(FKPartDef(id: "back-deephood-\(k)", slot: .back, name: "Deep hood \(roman(k))", family: "deephood",
                             pieces: [piece(.chest, cape, .cloth), piece(.chest, collar, .leather),
                                      piece(.head, hoodUp, .cloth)]))
    }
    return out
}

// MARK: - Catalog

public func fkMakeCatalog() -> [FKPartDef] {
    makeHeads() + makeHair() + makeHeadgear() + makeTorsos() + makeLegwear()
        + makeMainHand() + makeOffHand() + makeBack()
}

public let fkPartCatalog: [FKPartDef] = fkMakeCatalog()

public func fkParts(in slot: FKSlot) -> [FKPartDef] {
    fkPartCatalog.filter { $0.slot == slot }
}

public func fkPart(id: String) -> FKPartDef? {
    fkPartCatalog.first { $0.id == id }
}

public func fkDefaultPartID(for slot: FKSlot) -> String {
    switch slot {
    case .head: return "head-0"
    case .hair: return "hair-crop-0"
    case .headgear: return "headgear-none"
    case .torso: return "torso-tunic-2"
    case .legwear: return "legwear-boots-2"
    case .mainHand: return "mainhand-sword-2"
    case .offHand: return "offhand-round-2"
    case .back: return "back-cloak-2"
    }
}
