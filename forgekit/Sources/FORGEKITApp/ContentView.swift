#if os(macOS)
import SwiftUI
import ForgekitCore

struct ContentView: View {
    @EnvironmentObject var model: DocumentModel
    @State private var selection: Panel? = .parts

    enum Panel: String, CaseIterable, Identifiable {
        case figure = "Figure"
        case parts = "Parts"
        case gallery = "Gallery"
        case posing = "Posing"
        case bases = "Bases"
        case materials = "Materials"
        case importModels = "Import"
        case export = "Export"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationSplitView {
            List(Panel.allCases, selection: $selection) { panel in
                Label(panel.rawValue, systemImage: icon(for: panel)).tag(panel)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
        } detail: {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ViewportView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Divider()
                    panelView
                        .frame(width: 340)
                        .frame(maxHeight: .infinity)
                        .background(Color(nsColor: .underPageBackgroundColor))
                }
                Divider()
                HStack {
                    Text(model.status).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
            }
        }
        .navigationTitle("FORGEKIT 0.4.5 (working title)")
        .onAppear {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            let env = ProcessInfo.processInfo.environment
            if let name = env["FORGEKIT_PANEL"], let panel = Panel.allCases.first(where: { $0.rawValue.lowercased() == name.lowercased() }) {
                selection = panel
            }
            model.runCIHooks()
            if let path = env["FORGEKIT_SNAPSHOT"], !path.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { model.writeSnapshot(to: path) }
            }
        }
    }

    private func icon(for panel: Panel) -> String {
        switch panel {
        case .figure: return "person.stand"
        case .parts: return "square.grid.2x2"
        case .gallery: return "photo.on.rectangle"
        case .posing: return "figure.arms.open"
        case .bases: return "circle.hexagongrid"
        case .materials: return "paintpalette"
        case .importModels: return "square.and.arrow.down"
        case .export: return "square.and.arrow.up"
        }
    }

    @ViewBuilder
    private var panelView: some View {
        switch selection {
        case .figure: FigurePanel()
        case .parts: PartsPanel()
        case .gallery: GalleryPanel()
        case .posing: PosePanel()
        case .bases: BasePanel()
        case .materials: MaterialsPanel()
        case .importModels: ImportPanel()
        case .export: ExportPanel()
        case .none: Text("Select a panel").foregroundStyle(.secondary).padding()
        }
    }
}

struct FigurePanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Figure").font(.headline)
            LabeledContent("Height", value: "\(Int(model.project.figure.heightMM)) mm")
            Slider(value: Binding(get: { Double(model.project.figure.heightMM) },
                                  set: { model.project.figure.heightMM = Float($0) }), in: 28...75, step: 1)
            LabeledContent("Build", value: String(format: "%.2f", model.project.figure.build))
            Slider(value: Binding(get: { Double(model.project.figure.build) },
                                  set: { model.project.figure.build = Float($0) }), in: 0.8...1.3)
            HStack {
                ForEach(fkStandardScalesMM, id: \.self) { mm in
                    Button("\(Int(mm))") { model.project.figure.heightMM = mm }
                }
            }
            Text("Standard scales in mm. Height and build apply live.")
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
    }
}

struct PartsPanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Parts").font(.headline)
                ForEach(FKSlot.allCases, id: \.rawValue) { slot in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(label(for: slot)).font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: Binding(
                            get: { model.project.figure.partID(for: slot) },
                            set: { model.project.figure.setPart($0, for: slot) })) {
                            ForEach(fkParts(in: slot), id: \.id) { part in
                                Text(part.name).tag(part.id)
                            }
                        }
                        .labelsHidden()
                    }
                }
            }
            .padding()
        }
    }

    private func label(for slot: FKSlot) -> String {
        switch slot {
        case .head: return "Head"
        case .hair: return "Hair"
        case .headgear: return "Headgear"
        case .torso: return "Outfit"
        case .legwear: return "Legwear"
        case .mainHand: return "Main hand"
        case .offHand: return "Off hand"
        case .back: return "Back"
        }
    }
}

struct PosePanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        VStack(alignment: .leading) {
            Text("Poses (\(fkPoseCatalog.count))").font(.headline).padding([.top, .horizontal])
            List(fkPoseCatalog, id: \.name, selection: Binding<String?>(
                get: { model.project.figure.poseName },
                set: { if let n = $0 { model.project.figure.poseName = n } })) { pose in
                Text(pose.name.capitalized).tag(pose.name)
            }
        }
    }
}

struct BasePanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        VStack(alignment: .leading) {
            Text("Bases (\(fkBaseCatalog.count))").font(.headline).padding([.top, .horizontal])
            List(fkBaseCatalog, id: \.id, selection: Binding<String?>(
                get: { model.project.figure.baseID },
                set: { if let n = $0 { model.project.figure.baseID = n } })) { base in
                Text(base.name).tag(base.id)
            }
        }
    }
}

struct MaterialsPanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Materials").font(.headline)
            row("Skin", .skin)
            row("Cloth", .cloth)
            row("Leather", .leather)
            row("Metal", .metal)
            row("Accent", .accent)
            row("Hair", .hair)
            Spacer()
        }
        .padding()
    }

    private func row(_ title: String, _ role: FKRole) -> some View {
        ColorPicker(title, selection: Binding(get: { model.color(role) }, set: { model.setColor(role, $0) }),
                    supportsOpacity: false)
    }
}

struct ImportPanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Import").font(.headline)
                Text("STL, OBJ, GLB and 3MF models load as extra parts. Each is centered, sized to about 20 mm and placed beside the figure.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Import model…") { model.importModel() }
                ForEach(Array(model.project.importedParts.enumerated()), id: \.offset) { index, part in
                    GroupBox(part.name) {
                        VStack(alignment: .leading) {
                            slider("Scale", Binding(get: { Double(model.project.importedParts[index].scale) },
                                                    set: { model.project.importedParts[index].scale = Float($0) }), 0.05...6)
                            ForEach(0..<3, id: \.self) { axis in
                                slider("Move \(["X", "Y", "Z"][axis])", Binding(
                                    get: { Double(model.project.importedParts[index].translation[axis]) },
                                    set: { model.project.importedParts[index].translation[axis] = Float($0) }), -60...60)
                            }
                            ForEach(0..<3, id: \.self) { axis in
                                slider("Rotate \(["X", "Y", "Z"][axis])", Binding(
                                    get: { Double(model.project.importedParts[index].rotationDegrees[axis]) },
                                    set: { model.project.importedParts[index].rotationDegrees[axis] = Float($0) }), -180...180)
                            }
                            Button("Remove") { model.project.importedParts.remove(at: index) }
                        }
                    }
                }
            }
            .padding()
        }
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title).font(.caption).frame(width: 70, alignment: .leading)
            Slider(value: value, in: range)
        }
    }
}

struct ExportPanel: View {
    @EnvironmentObject var model: DocumentModel
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export").font(.headline)
            Picker("Format", selection: $model.exportFormat) {
                ForEach(FKMeshFormat.allCases, id: \.rawValue) { f in Text(f.rawValue.uppercased()).tag(f) }
            }
            .pickerStyle(.segmented)
            LabeledContent("Print height", value: "\(Int(model.targetScaleMM)) mm")
            Slider(value: Binding(get: { Double(model.targetScaleMM) }, set: { model.targetScaleMM = Float($0) }), in: 20...150, step: 1)
            Button("Export model…") { model.exportModel() }
            Divider()
            Text("Project").font(.subheadline)
            HStack {
                Button("Open…") { model.openProject() }
                Button("Save…") { model.saveProject() }
            }
            Text("The project file embeds imported models.").font(.caption).foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
    }
}
#endif

#if os(macOS)
struct GalleryPanel: View {
    @EnvironmentObject var model: DocumentModel
    @State private var slot: FKSlot = .mainHand

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Gallery").font(.headline)
            Picker("Slot", selection: $slot) {
                ForEach(FKSlot.allCases, id: \.rawValue) { s in Text(s.rawValue).tag(s) }
            }
            .labelsHidden()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(fkParts(in: slot), id: \.id) { part in
                        Button {
                            model.project.figure.setPart(part.id, for: slot)
                        } label: {
                            VStack(spacing: 2) {
                                ThumbnailView(partID: part.id, slot: slot)
                                    .frame(width: 88, height: 88)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6)
                                        .stroke(model.project.figure.partID(for: slot) == part.id ? Color.accentColor : Color.clear, lineWidth: 2))
                                Text(part.name).font(.caption2).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding()
    }
}

struct ThumbnailView: View {
    let partID: String
    let slot: FKSlot
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image = image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Color(nsColor: .controlBackgroundColor)
            }
        }
        .onAppear { if image == nil { image = ThumbnailCache.shared.thumbnail(partID: partID, slot: slot) } }
    }
}
#endif
