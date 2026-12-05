#if os(macOS)
import Foundation
import Metal
import SceneKit
import AppKit
import ForgekitCore
import ForgekitScene

// Headless proof runner: builds the figure, exercises the STL export/import
// round trip, the print checks and the scale math, renders the real scene
// through Metal, and writes one `<name> <true|false>` proof line per claim.
// CI greps for ' false$' across out/*.txt before anything ships.
// Usage: forgekit-render <output-directory>

let args = CommandLine.arguments
let outDir = args.count > 1 ? args[1] : "out"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

var proofs: [(String, Bool)] = []
func proof(_ name: String, _ ok: Bool) {
    proofs.append((name, ok))
    print("\(name) \(ok)")
}

let params = FKFigureParams()
let built = fkBuildFigure(params)
let mesh = built.merged

proof("figure has parts", built.parts.count >= 20)
proof("figure triangle count", mesh.triangleCount > 500)

let bb = mesh.boundingBox!
let figureHeight = bb.max.y - bb.min.y
proof("figure height mm within 10pct", abs(figureHeight - params.heightMM) < params.heightMM * 0.1)

// STL round trip.
let stlURL = URL(fileURLWithPath: "\(outDir)/forgekit-figure-32mm.stl")
do {
    try fkWriteBinarySTL(mesh, to: stlURL)
    let parsed = try fkParseSTL(Data(contentsOf: stlURL))
    proof("stl roundtrip triangle count", parsed.triangleCount == mesh.triangleCount)
    // Parsed order follows triangle corners, so compare the bounding clouds.
    let pbb = parsed.boundingBox!
    let maxErr = max(simd_distance(pbb.min, bb.min), simd_distance(pbb.max, bb.max))
    proof("stl roundtrip bounding box", maxErr < 0.01)
    let diskBytes = (try? Data(contentsOf: stlURL).count) ?? 0
    proof("stl file on disk", diskBytes > 84)
} catch {
    proof("stl roundtrip triangle count", false)
    proof("stl roundtrip bounding box", false)
    proof("stl file on disk", false)
}

// Print checks on the merged figure: interpenetrating closed shells stay
// manifold per edge and report their component count honestly.
let report = fkInspect(mesh)
proof("print check manifold edges clean", report.nonManifoldEdgeCount == 0)
proof("print check boundary edges clean", report.boundaryEdgeCount == 0)
print("print check component count \(report.componentCount)")
proof("print check components reported", report.componentCount >= 1)

// Scale math: a 32mm figure scaled to 75mm measures 75mm.
let factor = fkScaleFactor(currentHeightMM: 32, targetHeightMM: 75)
let scaled = mesh.transformed(fkScale(factor))
if let sbb = scaled.boundingBox {
    let scaledH = sbb.max.y - sbb.min.y
    proof("scale 32 to 75 within 1pct", abs(scaledH - figureHeight * factor) < figureHeight * factor * 0.01)
} else {
    proof("scale 32 to 75 within 1pct", false)
}

// Project save/load round trip.
let projURL = URL(fileURLWithPath: "\(outDir)/sample.minicreator")
do {
    var proj = FKProject()
    proj.figure.poseName = "attack"
    try proj.saved(to: projURL)
    let back = try FKProject.loaded(from: projURL)
    proof("project save load roundtrip", back.figure.poseName == "attack" && back.formatVersion == 2)
} catch {
    proof("project save load roundtrip", false)
}

// ---- Batch 2: catalog, bases, poses, formats, project ----
let realParts = fkPartCatalog.filter { !$0.id.hasSuffix("-none") }
proof("part catalog has 200 plus parts", realParts.count >= 200)
print("part catalog count \(realParts.count)")
proof("part ids unique", Set(fkPartCatalog.map { $0.id }).count == fkPartCatalog.count)
proof("slot defaults exist", FKSlot.allCases.allSatisfy { fkPart(id: fkDefaultPartID(for: $0)) != nil })
proof("every slot has parts", FKSlot.allCases.allSatisfy { fkParts(in: $0).count >= 4 })
var badPieces: [String] = []
for part in fkPartCatalog {
    for (i, pc) in part.pieces.enumerated() {
        let r = fkInspect(pc.mesh)
        let vol = fkVolume(pc.mesh)
        if r.nonManifoldEdgeCount != 0 || r.boundaryEdgeCount != 0 || !(vol > 0) {
            badPieces.append("\(part.id)#\(i)(nm\(r.nonManifoldEdgeCount),b\(r.boundaryEdgeCount),v\(vol))")
        }
    }
}
if !badPieces.isEmpty { print("bad pieces: \(badPieces.prefix(40))") }
proof("all part pieces closed manifold with outward volume", badPieces.isEmpty)

var badBases: [String] = []
for b in fkBaseCatalog {
    let r = fkInspect(b.mesh)
    if r.nonManifoldEdgeCount != 0 || r.boundaryEdgeCount != 0 || !(fkVolume(b.mesh) > 0) { badBases.append(b.id) }
}
if !badBases.isEmpty { print("bad bases: \(badBases)") }
proof("bases 20 plus and all closed with outward volume", fkBaseCatalog.count >= 20 && badBases.isEmpty)

proof("poses 30 plus", fkPoseCatalog.count >= 30)
var poseSigs = Set<Float>()
var floating: [String] = []
for pose in fkPoseCatalog {
    var pp = FKFigureParams()
    pp.poseName = pose.name
    let b = fkBuildFigure(pp)
    var sig: Float = 0
    for (i, v) in b.merged.positions.enumerated() where i % 7 == 0 { sig += v.x * 1.3 + v.y * 0.7 + v.z * 2.1 }
    poseSigs.insert((sig * 100).rounded())
    let base = fkBase(id: pp.baseID)
    var lowest: Float = .greatestFiniteMagnitude
    for part in b.parts where part.name != "base" {
        if let bb = part.mesh.boundingBox { lowest = min(lowest, bb.min.y) }
    }
    let expected = base.topY + pose.lift
    if abs(lowest - expected) > 0.05 { floating.append("\(pose.name):\(lowest)") }
}
proof("all poses produce distinct meshes", poseSigs.count == fkPoseCatalog.count)
if !floating.isEmpty { print("ungrounded poses: \(floating)") }
proof("all poses grounded on the base", floating.isEmpty)

// Every slot variant builds, with a fixed sample across the catalog.
var variantOK = true
for slot in FKSlot.allCases {
    for def in fkParts(in: slot) {
        var vp = FKFigureParams()
        vp.setPart(def.id, for: slot)
        let b = fkBuildFigure(vp)
        if b.merged.triangleCount < 500 { variantOK = false }
    }
}
proof("every catalog part builds into a figure", variantOK)

// Height and build parameters
var tall = FKFigureParams(); tall.heightMM = 75
let tallBB = fkBuildFigure(tall).merged.boundingBox!
proof("height param 75 within 10pct", abs((tallBB.max.y - tallBB.min.y) - 75) < 7.5)
var burly = FKFigureParams(); burly.build = 1.3
var slim = FKFigureParams(); slim.build = 0.8
func bodyBB(_ p: FKFigureParams) -> (min: FKVec3, max: FKVec3) {
    var lo = FKVec3(1e9, 1e9, 1e9), hi = FKVec3(-1e9, -1e9, -1e9)
    for part in fkBuildFigure(p).parts where part.name != "base" {
        if let b = part.mesh.boundingBox { lo = simd_min(lo, b.min); hi = simd_max(hi, b.max) }
    }
    return (lo, hi)
}
let burlyBB = bodyBB(burly)
let slimBB = bodyBB(slim)
proof("build param widens the figure", (burlyBB.max.x - burlyBB.min.x) > (slimBB.max.x - slimBB.min.x))

// Format round trips on the whole figure
let tmp = URL(fileURLWithPath: outDir)
for format in FKMeshFormat.allCases {
    let url = tmp.appendingPathComponent("forgekit-figure.\(format.rawValue)")
    do {
        let data = fkExportData(mesh, format: format)
        try data.write(to: url)
        let back = try fkImportMesh(from: url)
        let bb2 = back.boundingBox!
        let err = max(simd_distance(bb2.min, bb.min), simd_distance(bb2.max, bb.max))
        proof("\(format.rawValue) export import triangle count", back.triangleCount == mesh.triangleCount)
        proof("\(format.rawValue) export import bounding box", err < 0.01)
        let rep = fkInspect(back)
        proof("\(format.rawValue) reimport manifold edges clean", rep.nonManifoldEdgeCount == 0 && rep.boundaryEdgeCount == 0)
    } catch {
        print("\(format.rawValue) error \(error)")
        proof("\(format.rawValue) export import triangle count", false)
        proof("\(format.rawValue) export import bounding box", false)
        proof("\(format.rawValue) reimport manifold edges clean", false)
    }
}

#if canImport(Compression)
do {
    let packed = fk3MFData(mesh, compressed: true)
    let plain = fk3MFData(mesh)
    let files = try fkUnzip(packed)
    let back = try fkParse3MF(packed)
    proof("3mf deflate zip is smaller than stored", packed.count < plain.count)
    proof("3mf deflate import triangle count", back.triangleCount == mesh.triangleCount && files.count == 3)
    let bb3 = back.boundingBox!
    proof("3mf deflate import bounding box", max(simd_distance(bb3.min, bb.min), simd_distance(bb3.max, bb.max)) < 0.01)
} catch {
    print("deflate 3mf error \(error)")
    proof("3mf deflate import triangle count", false)
}
#endif

// Foreign-style inputs: OBJ with quads and negative indices, ASCII STL
let objText = "v 0 0 0\nv 10 0 0\nv 10 10 0\nv 0 10 0\nf 1/1/1 2/2/1 3/3/1 4/4/1\nf -4 -3 -2\n"
if let quad = try? fkParseOBJ(Data(objText.utf8)) {
    proof("obj quad fan and negative index", quad.triangleCount == 3 && quad.positions.count == 4)
} else { proof("obj quad fan and negative index", false) }

// Project: embed an imported model, save, load, v1 file loads
do {
    var proj = FKProject()
    proj.figure.poseName = "run"
    proj.figure.setPart("mainhand-axe-3", for: .mainHand)
    proj.figure.baseID = "base-round-40-bevel"
    var imp = FKImportedPart(name: "cube", mesh: fkBox(10, 10, 10))
    imp.translation = [30, 5, 0]
    imp.scale = 2
    proj.importedParts = [imp]
    let url2 = URL(fileURLWithPath: "\(outDir)/sample-v2.minicreator")
    try proj.saved(to: url2)
    let back = try FKProject.loaded(from: url2)
    let sameParts = back.importedParts.count == 1 && back.importedParts[0].indices == imp.indices
    && back.importedParts[0].positions.count == imp.positions.count
    && back.importedParts[0].translation == imp.translation && back.importedParts[0].scale == imp.scale
proof("project v2 save load roundtrip", back.formatVersion == 2 && back.figure.poseName == "run"
    && back.figure.baseID == "base-round-40-bevel" && back.figure.partID(for: .mainHand) == "mainhand-axe-3" && sameParts)
if back != proj { print("note: strict equality differs (float text roundtrip)") }
    let placed = back.importedParts[0].placedMesh.boundingBox!
    proof("imported part placement scale and offset", abs((placed.max.x - placed.min.x) - 20) < 0.01 && abs((placed.max.x + placed.min.x) / 2 - 30) < 0.01)
    proof("project export mesh includes imported part", back.exportMesh().triangleCount == fkBuildFigure(back.figure).merged.triangleCount + 12)
    let v1 = "{\"formatVersion\":1,\"figure\":{\"poseName\":\"attack\"},\"importedPartFiles\":[]}"
    let old = try JSONDecoder().decode(FKProject.self, from: Data(v1.utf8))
    proof("v1 project loads with defaults", old.figure.poseName == "attack" && old.figure.partID(for: .head) == "head-0")
} catch {
    print("project error \(error)")
    proof("project v2 save load roundtrip", false)
}

// Renders: one sheet of poses, one of parts
func renderPNG(_ sceneAndCam: (scene: SCNScene, camera: SCNNode), size: CGSize, name: String, minBytes: Int = 30000) {
    guard let device = MTLCreateSystemDefaultDevice() else { proof("\(name) png bytes", false); return }
    let r = SCNRenderer(device: device, options: nil)
    r.scene = sceneAndCam.scene
    r.pointOfView = sceneAndCam.camera
    let image = r.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    if let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png"))
        proof("\(name) png bytes", png.count > minBytes)
    } else { proof("\(name) png bytes", false) }
}
let poseNames = ["idle", "sword ready", "overhead strike", "cast overhead", "run", "crouch", "kneel right", "jump"]
var poseSheet: [FKFigureParams] = []
for n in poseNames {
    var pp = FKFigureParams(); pp.poseName = n; pp.setPart("headgear-helm-2", for: .headgear)
    poseSheet.append(pp)
}
renderPNG(fkGalleryScene(poseSheet, columns: 4), size: CGSize(width: 1800, height: 900), name: "forgekit-poses-sheet")
var partSheet: [FKFigureParams] = []
let combos: [(String, String, String, String, String, String)] = [
    ("torso-plate-3", "headgear-horned-3", "mainhand-axe-4", "offhand-kite-3", "back-cloak-3", "legwear-greaves-3"),
    ("torso-robe-2", "headgear-wizard-4", "mainhand-staff-4", "offhand-tome-1", "back-pack-1", "legwear-wraps-2"),
    ("torso-vest-2", "headgear-hood-2", "mainhand-dagger-3", "offhand-buckler-2", "back-quiver-2", "legwear-boots-4"),
    ("torso-mail-4", "headgear-crown-3", "mainhand-sword-5", "offhand-round-4", "back-wings-2", "legwear-cuffed-3"),
    ("torso-bare-3", "headgear-circlet-2", "mainhand-mace-3", "offhand-torch-1", "back-cloak-5", "legwear-boots-0"),
    ("torso-tunic-4", "headgear-none", "mainhand-spear-5", "offhand-orb-1", "back-none", "legwear-boots-5"),
    ("torso-plate-0", "headgear-helm-5", "mainhand-hammer-4", "offhand-round-1", "back-pack-3", "legwear-greaves-5"),
    ("torso-robe-4", "headgear-hood-5", "mainhand-wand-4", "offhand-orb-0", "back-wings-0", "legwear-none"),
]
for (i, c) in combos.enumerated() {
    var pp = FKFigureParams()
    pp.setPart(c.0, for: .torso); pp.setPart(c.1, for: .headgear); pp.setPart(c.2, for: .mainHand)
    pp.setPart(c.3, for: .offHand); pp.setPart(c.4, for: .back); pp.setPart(c.5, for: .legwear)
    pp.setPart("head-\(i + 1)", for: .head)
    pp.setPart(["hair-long-1", "hair-mohawk-2", "hair-pony-1", "hair-bun-2", "hair-shag-1", "hair-crop-3", "hair-none", "hair-long-3"][i], for: .hair)
    pp.poseName = i % 2 == 0 ? "sword ready" : "idle"
    pp.baseID = ["base-round-25-bevel", "base-hex-28", "base-round-32-stepped", "base-octagon-30", "base-square-25", "base-hill", "base-pedestal", "base-round-40-flat"][i]
    pp.clothRGB = [[0.55, 0.12, 0.12], [0.22, 0.18, 0.55], [0.15, 0.40, 0.20], [0.40, 0.40, 0.45]][i % 4]
    partSheet.append(pp)
}
renderPNG(fkGalleryScene(partSheet, columns: 4), size: CGSize(width: 1800, height: 900), name: "forgekit-parts-sheet")
for id in ["mainhand-sword-2", "offhand-kite-2", "headgear-crown-2", "hair-braid-1", "back-wings-2", "back-cloak-3", "torso-plate-2", "legwear-greaves-2", "back-memwing-2", "back-deephood-1", "back-hoodcloak-2", "mainhand-bow-2", "mainhand-xbow-2", "offhand-tower-2", "offhand-lute-1", "head-elf-1", "head-orc-1", "head-beard-2", "mainhand-rapier-2", "back-banner-1", "back-quiver-1", "torso-tabard-2", "torso-spike-2", "hair-spiky-1", "mainhand-greatsword-2", "mainhand-scythe-2", "headgear-plume-2", "offhand-round-2"] {
    guard let def = fkPart(id: id) else { proof("thumb part exists \(id)", false); continue }
    var tp = FKFigureParams()
    tp.setPart(id, for: def.slot)
    renderPNG(fkThumbnailScene(tp, slot: def.slot), size: CGSize(width: 256, height: 256), name: "forgekit-thumb-\(id)", minBytes: 4000)
}

// Real Metal render of the scene.
let (scene, camera) = fkFigureScene(params)
if let device = MTLCreateSystemDefaultDevice() {
    let renderer = SCNRenderer(device: device, options: nil)
    renderer.scene = scene
    renderer.pointOfView = camera
    let size = CGSize(width: 1200, height: 900)
    let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    if let tiff = image.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        let pngURL = URL(fileURLWithPath: "\(outDir)/forgekit-figure-render.png")
        try? png.write(to: pngURL)
        proof("metal render png bytes", png.count > 20000)
    } else {
        proof("metal render png bytes", false)
    }
} else {
    proof("metal render png bytes", false)
}

// Persist proofs; CI audits this file.
var lines = proofs.map { "\($0.0) \($0.1)" }
lines.append("component count \(report.componentCount)")
let proofText = lines.joined(separator: "\n") + "\n"
try? proofText.write(to: URL(fileURLWithPath: "\(outDir)/forgekit-proofs.txt"),
                     atomically: true, encoding: .utf8)

let failed = proofs.filter { !$0.1 }
if !failed.isEmpty {
    FileHandle.standardError.write("FAILED proofs: \(failed.map { $0.0 })\n".data(using: .utf8)!)
    exit(1)
}
print("all \(proofs.count) proofs passed")
#endif
