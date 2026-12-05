import CopypastaCore
import SwiftUI

/// Entry point. copypasta lives in the menu bar only (LSUIElement), with no Dock icon.
@main
struct CopypastaApp: App {
    var body: some Scene {
        MenuBarExtra {
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            // Not a template image: the asset has its own light (black) and dark (white) variants.
            Image("MenuBarIcon")
                .renderingMode(.original)
                .accessibilityLabel(AppIdentity.name)
        }
        .menuBarExtraStyle(.menu)
    }
}
