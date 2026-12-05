import CopypastaCore
import SwiftUI

/// Entry point. copypasta lives in the menu bar only (LSUIElement), with no Dock icon.
@main
struct CopypastaApp: App {
    var body: some Scene {
        MenuBarExtra(AppIdentity.name, systemImage: "doc.on.clipboard") {
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .menuBarExtraStyle(.menu)
    }
}
