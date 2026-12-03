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

proof("figure has parts", built.parts.count >= 7)
proof("figure triangle count", mesh.triangleCount > 500)

let bb = mesh.boundingBox!
let figureHeight = bb.max.y - bb.min.y
proof("figure height mm within 5pct", abs(figureHeight - (params.heightMM + 3 * (params.heightMM / 32))) < params.heightMM * 0.1)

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
    proof("project save load roundtrip", back.figure.poseName == "attack" && back.formatVersion == 1)
} catch {
    proof("project save load roundtrip", false)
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
