#if os(macOS)
import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ForgekitCore

/// The live document: every panel edits this, the viewport redraws from it.
final class DocumentModel: ObservableObject {
    @Published var project = FKProject()
    @Published var status = "Ready"
    @Published var exportFormat: FKMeshFormat = .stl
    @Published var targetScaleMM: Float = 32

    var projectURL: URL?

    func color(_ role: FKRole) -> Color {
        let c = project.figure.color(for: role)
        return Color(.sRGB, red: Double(c[0]), green: Double(c[1]), blue: Double(c[2]))
    }

    func setColor(_ role: FKRole, _ color: Color) {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.gray
        let v: [Float] = [Float(ns.redComponent), Float(ns.greenComponent), Float(ns.blueComponent)]
        switch role {
        case .skin: project.figure.skinRGB = v
        case .cloth: project.figure.clothRGB = v
        case .leather: project.figure.leatherRGB = v
        case .metal: project.figure.metalRGB = v
        case .accent: project.figure.accentRGB = v
        case .hair: project.figure.hairRGB = v
        case .eye: break
        }
    }

    func importModel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["stl", "obj", "glb", "3mf"].compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = true
        panel.message = "Import STL, OBJ, GLB or 3MF models as extra parts"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls { importModel(at: url) }
    }

    func importModel(at url: URL) {
        do {
            var mesh = try fkImportMesh(from: url)
            // Center on X/Z, sit on the ground, and fit to a sensible size.
            if let bb = mesh.boundingBox {
                let size = max(bb.max.x - bb.min.x, max(bb.max.y - bb.min.y, bb.max.z - bb.min.z))
                let fit: Float = size > 0 ? 20 / size : 1
                mesh = mesh.transformed(fkTranslation(-(bb.min.x + bb.max.x) / 2, -bb.min.y, -(bb.min.z + bb.max.z) / 2))
                var part = FKImportedPart(name: url.deletingPathExtension().lastPathComponent, mesh: mesh)
                part.scale = fit
                part.translation = [28, fkBase(id: project.figure.baseID).topY, 0]
                project.importedParts.append(part)
                project.importedPartFiles.append(url.lastPathComponent)
                status = "Imported \(url.lastPathComponent): \(mesh.triangleCount) triangles"
            }
        } catch {
            status = "Import failed for \(url.lastPathComponent): \(error)"
        }
    }

    func exportModel() {
        let panel = NSSavePanel()
        let ext = exportFormat.rawValue
        panel.allowedContentTypes = [UTType(filenameExtension: ext)].compactMap { $0 }
        panel.nameFieldStringValue = "forgekit-figure.\(ext)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        var mesh = project.exportMesh()
        if let bb = mesh.boundingBox, targetScaleMM > 0 {
            let current = bb.max.y - bb.min.y
            mesh = mesh.transformed(fkScale(fkScaleFactor(currentHeightMM: current, targetHeightMM: targetScaleMM)))
        }
        do {
            try fkExportData(mesh, format: exportFormat).write(to: url, options: .atomic)
            let report = fkInspect(mesh)
            status = "Exported \(url.lastPathComponent): \(mesh.triangleCount) triangles, \(report.nonManifoldEdgeCount + report.boundaryEdgeCount) open or bad edges"
        } catch {
            status = "Export failed: \(error)"
        }
    }

    func saveProject() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "minicreator")].compactMap { $0 }
        panel.nameFieldStringValue = projectURL?.lastPathComponent ?? "figure.minicreator"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try project.saved(to: url)
            projectURL = url
            status = "Saved \(url.lastPathComponent)"
        } catch { status = "Save failed: \(error)" }
    }

    func openProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "minicreator")].compactMap { $0 }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            project = try FKProject.loaded(from: url)
            projectURL = url
            status = "Opened \(url.lastPathComponent)"
        } catch { status = "Open failed: \(error)" }
    }
}
#endif
