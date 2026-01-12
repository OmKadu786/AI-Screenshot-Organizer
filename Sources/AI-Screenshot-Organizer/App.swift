import SwiftUI
import AppKit

@main
struct AIScreenShotSorterApp: App {
    init() {
        // This ensures the app window appears on top when launched via terminal/VS Code
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}