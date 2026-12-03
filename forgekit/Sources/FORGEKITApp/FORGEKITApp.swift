#if os(macOS)
import SwiftUI

@main
struct FORGEKITApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1200, height: 760)
    }
}
#endif
