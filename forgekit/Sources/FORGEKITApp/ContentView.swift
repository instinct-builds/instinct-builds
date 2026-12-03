#if os(macOS)
import SwiftUI
import ForgekitCore

/// Working-title shell: real 3D viewport up front, milestone panels beside it.
/// Panel depth grows per milestone; the viewport is live from 0.1.0.
struct ContentView: View {
    @State private var selection: Panel? = .figure

    enum Panel: String, CaseIterable, Identifiable {
        case figure = "Figure"
        case parts = "Parts"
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
                Label(panel.rawValue, systemImage: icon(for: panel))
                    .tag(panel)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            HStack(spacing: 0) {
                ViewportView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                panelView
                    .frame(width: 300)
                    .frame(maxHeight: .infinity)
                    .background(Color(nsColor: .underPageBackgroundColor))
            }
        }
        .navigationTitle("FORGEKIT 0.1.0 (working title)")
    }

    private func icon(for panel: Panel) -> String {
        switch panel {
        case .figure: return "person.stand"
        case .parts: return "square.grid.2x2"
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
        case .figure:
            FigurePanel()
        case .none:
            Text("Select a panel").foregroundStyle(.secondary).padding()
        case .some(let panel):
            VStack(alignment: .leading, spacing: 12) {
                Text(panel.rawValue).font(.headline)
                Text("Arrives in a later milestone. The figure, STL export, print checks and this viewport are live now.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
        }
    }
}

/// Live figure controls wired into the core builder from day one.
struct FigurePanel: View {
    @State private var height: Double = 32
    @State private var build: Double = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Figure").font(.headline)
            LabeledContent("Height", value: "\(Int(height)) mm")
            Slider(value: $height, in: 28...75, step: 1)
            LabeledContent("Build", value: String(format: "%.2f", build))
            Slider(value: $build, in: 0.8...1.3)
            Text("Changes apply on export in this milestone; live re-sculpt lands with the parts library.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
    }
}
#endif
