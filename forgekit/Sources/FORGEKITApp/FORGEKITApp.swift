#if os(macOS)
import SwiftUI

@main
struct FORGEKITApp: App {
    @StateObject private var model = DocumentModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1200, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Project…") { model.openProject() }.keyboardShortcut("o")
                Button("Save Project…") { model.saveProject() }.keyboardShortcut("s")
                Divider()
                Button("Import Model…") { model.importModel() }.keyboardShortcut("i")
                Button("Export…") { model.exportModel() }.keyboardShortcut("e")
            }
        }
    }
}
#endif
