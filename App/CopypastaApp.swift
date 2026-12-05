import CopypastaCore
import SwiftUI

/// Entry point. copypasta lives in the menu bar only (LSUIElement), with no Dock icon.
@main
struct CopypastaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra(AppIdentity.name, systemImage: "doc.on.clipboard") {
            Button("Open history") { appDelegate.picker.toggle() }
            Divider()
            OpenSettingsButton()
            Divider()
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let picker = PickerController()
    private let hotkey = HotkeyController()
    private let onboarding = AccessibilityOnboarding()

    func applicationDidFinishLaunching(_ notification: Notification) {
        hotkey.onTogglePicker = { [weak self] in self?.picker.toggle() }
        onboarding.showIfNeeded()
    }
}
