import AppKit
import KeyboardShortcuts
import SwiftUI

/// The Settings window: toolbar tabs per the design brief. Step 6 fills in General, Privacy and Appearance.
struct SettingsView: View {
    var body: some View {
        TabView {
            PlaceholderTab(text: "History size, launch at login and maximum item size arrive in a later build.")
                .tabItem { Label("General", systemImage: "gearshape") }
            ShortcutsTab()
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
            PlaceholderTab(text: "Sensitive item lifetime, pause capture and clear history arrive in a later build.")
                .tabItem { Label("Privacy", systemImage: "hand.raised") }
            PlaceholderTab(text: "Light, dark or system appearance arrives in a later build.")
                .tabItem { Label("Appearance", systemImage: "paintbrush") }
        }
        .frame(width: 480)
        // A menu bar app goes back to having no Dock icon once Settings closes.
        .onDisappear { NSApp.setActivationPolicy(.accessory) }
    }
}

private struct ShortcutsTab: View {
    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Open history:", name: .togglePicker)
            Text("Avoid shortcuts that use only ⌥ and ⇧: macOS blocks them in password fields.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
    }
}

private struct PlaceholderTab: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 120)
            .padding(20)
    }
}

/// Menu item that opens Settings and brings it to the front. A menu bar app has to switch to the
/// regular activation policy for a moment, or the window opens behind other apps.
struct OpenSettingsButton: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Settings…") {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            openSettings()
        }
        .keyboardShortcut(",")
    }
}
