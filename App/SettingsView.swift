import AppKit
import CopypastaCore
import KeyboardShortcuts
import SwiftUI

/// Opens the Settings window. A menu bar app switches to the regular activation policy while it
/// is open, or the window would appear behind other apps; it switches back when it closes.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var window: NSWindow?
    /// The selected tab; What's new opens Settings on Shortcuts.
    private let navigation = SettingsNavigation()
    /// Called after the window is on screen, with the window; the picker shows a live preview.
    var onShow: ((NSWindow) -> Void)?
    /// Called when the window closes.
    var onClose: (() -> Void)?

    init(model: AppModel) {
        self.model = model
    }

    /// Shows Settings on `screen` (the picker's screen, or the one under the mouse), so the live
    /// preview strip and Settings are always on the same display.
    func show(on screen: NSScreen? = nil, tab: SettingsTab? = nil) {
        if let tab { navigation.tab = tab }
        if window == nil {
            let window = SettingsWindow(
                contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = String(localized: "copypasta Settings")
            window.contentView = NSHostingView(rootView: SettingsView(model: model, navigation: navigation))
            window.isReleasedWhenClosed = false
            // Follows the user across Spaces, like the preview strip below it.
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.delegate = self
            window.center()
            self.window = window
        }
        if let screen = screen ?? Self.screenUnderMouse { move(to: screen) }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        if let window { onShow?(window) }
    }

    /// Moves Settings onto `screen` (upper middle) unless it is already there.
    func move(to screen: NSScreen) {
        guard let window, window.screen != screen else { return }
        let area = screen.visibleFrame
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(x: area.midX - size.width / 2, y: area.maxY - size.height - area.height * 0.15))
    }

    private static var screenUnderMouse: NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        onClose?()
    }
}

/// The Settings window never becomes main, so the picker's live preview can be main and keep
/// its active Liquid Glass look while Settings has the keyboard.
private final class SettingsWindow: NSWindow {
    override var canBecomeMain: Bool { false }
}

enum SettingsTab: Hashable {
    case general, shortcuts, privacy, appearance
}

@MainActor
@Observable
final class SettingsNavigation {
    var tab: SettingsTab = .general
}

/// Settings: toolbar-style tabs per the design brief.
struct SettingsView: View {
    let model: AppModel
    @Bindable var navigation: SettingsNavigation

    var body: some View {
        TabView(selection: $navigation.tab) {
            GeneralTab(model: model)
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsTab.general)
            ShortcutsTab(settings: model.settings)
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }
                .tag(SettingsTab.shortcuts)
            PrivacyTab(model: model)
                .tabItem { Label("Privacy", systemImage: "hand.raised") }
                .tag(SettingsTab.privacy)
            AppearanceTab(settings: model.settings)
                .tabItem { Label("Appearance", systemImage: "paintbrush") }
                .tag(SettingsTab.appearance)
        }
        .padding(16)
        .frame(width: 520)
    }
}

// MARK: General

private struct GeneralTab: View {
    let model: AppModel
    @State private var customSize = false
    /// Why the last history size change was refused (too many pins for it).
    @State private var limitRefusal: String?
    /// A raised pin cap waiting for confirmation, and the value to go back to.
    @State private var pendingPinCap: Int?
    @State private var previousPinCap = SettingRanges.defaultPinCap
    /// Why the last pin cap change was refused (more items are pinned than it allows).
    @State private var pinCapRefusal: String?

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                Picker("History size", selection: presetBinding) {
                    ForEach(HistoryLimit.presets, id: \.self) { value in
                        Text("\(value)").tag(value)
                    }
                    Text("Custom").tag(0)
                }
                if customSize || !HistoryLimit.presets.contains(settings.historyLimit) {
                    LabeledContent("Custom size") {
                        HStack {
                            TextField("", value: limitBinding, format: .number)
                                .frame(width: 70)
                                .multilineTextAlignment(.trailing)
                            Stepper("", value: limitBinding, in: HistoryLimit.range).labelsHidden()
                            Text("1–500").foregroundStyle(.secondary).font(.caption)
                        }
                    }
                }
                if let limitRefusal {
                    Text(limitRefusal)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                LabeledContent("Pinned items") {
                    Stepper(value: pinCapBinding, in: SettingRanges.pinCap) {
                        Text("up to \(settings.pinCap)").monospacedDigit()
                    }
                }
                Text(pinCapNote(settings))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let pinCapRefusal {
                    Text(pinCapRefusal)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .alert(
                "Allow more pinned items?",
                isPresented: Binding(get: { pendingPinCap != nil }, set: { if !$0 { pendingPinCap = nil } })
            ) {
                Button("Keep \(pendingPinCap ?? 0)") { pendingPinCap = nil }
                Button("Revert", role: .cancel) {
                    model.settings.pinCap = previousPinCap
                    pendingPinCap = nil
                }
            } message: {
                Text(
                    "Pinned items always come first. With more than 5 they fill most of the strip, and the rest of the history won't fit on the first screen."
                )
            }
            Section {
                Toggle("Remember lock between openings", isOn: $settings.rememberLock)
                Text("When on, the picker opens locked if it was locked when it last closed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Launch at login", isOn: $settings.launchAtLogin)
                LabeledContent("Maximum item size") {
                    Stepper(value: $settings.maxItemMegabytes, in: SettingRanges.maxItemMegabytes) {
                        Text("\(settings.maxItemMegabytes) MB").monospacedDigit()
                    }
                }
                Text("Larger copies are not saved. File copies are always saved: they are only references.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Picker("Language", selection: $settings.language) {
                    Text("System").tag(AppSettings.Language.system)
                    Text(verbatim: "Українська").tag(AppSettings.Language.ukrainian)
                    Text(verbatim: "English").tag(AppSettings.Language.english)
                }
                if settings.language != settings.launchLanguage {
                    HStack {
                        Text("Restart copypasta to apply the new language.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Restart Now") { Relauncher.relaunch() }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var pinCapBinding: Binding<Int> {
        Binding {
            model.settings.pinCap
        } set: { value in
            let old = model.settings.pinCap
            let pinned = model.pinnedCount
            guard PinPolicy.canSetPinCap(value, pinnedCount: pinned) else {
                pinCapRefusal = String(localized: "Unpin items first: \(pinned) items are pinned.")
                return
            }
            pinCapRefusal = nil
            model.settings.pinCap = value
            if PinPolicy.needsWarning(from: old, to: value), pendingPinCap == nil {
                previousPinCap = old
                pendingPinCap = value
            } else if pendingPinCap != nil {
                pendingPinCap = value
            }
        }
    }

    private func pinCapNote(_ settings: AppSettings) -> String {
        let effective = settings.effectivePinCap
        if effective == 0 {
            return String(localized: "Pinning needs a history size of 2 or more.")
        }
        if effective < settings.pinCap {
            return String(localized: "Now up to \(effective): pins can take at most half the history size.")
        }
        return String(localized: "Pinned items stay first until you unpin them. They count toward the history size.")
    }

    /// Sets the history size unless the pinned items would no longer fit (then says why).
    private func setHistoryLimit(_ value: Int) {
        let value = HistoryLimit.clamp(value)
        let pinned = model.pinnedCount
        guard PinPolicy.canSetHistoryLimit(value, pinnedCount: pinned, setting: model.settings.pinCap) else {
            let minimum = PinPolicy.minimumHistoryLimit(pinnedCount: pinned)
            limitRefusal = String(
                localized: "Unpin items first: \(pinned) pinned items need a history size of at least \(minimum).")
            return
        }
        limitRefusal = nil
        model.settings.historyLimit = value
        model.applyHistoryLimit()
    }

    private var presetBinding: Binding<Int> {
        Binding {
            customSize || !HistoryLimit.presets.contains(model.settings.historyLimit) ? 0 : model.settings.historyLimit
        } set: { value in
            if value == 0 {
                customSize = true
            } else {
                customSize = false
                setHistoryLimit(value)
            }
        }
    }

    private var limitBinding: Binding<Int> {
        Binding {
            model.settings.historyLimit
        } set: { value in
            setHistoryLimit(value)
        }
    }
}

// MARK: Privacy

private struct PrivacyTab: View {
    let model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Section {
                LabeledContent("Sensitive item lifetime") {
                    Stepper(value: $settings.sensitiveLifetimeMinutes, in: SettingRanges.sensitiveLifetimeMinutes) {
                        Text(lifetimeText(settings.sensitiveLifetimeMinutes)).monospacedDigit()
                    }
                }
                Text(
                    "Items that password managers mark as concealed or transient are saved masked, with a red star. They are deleted after you paste them from the picker or when their lifetime ends, and then also removed from the clipboard."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                Toggle("Skip transient items", isOn: $settings.skipTransient)
            }
            Section {
                if settings.isPaused {
                    LabeledContent("Capture is paused") {
                        Button("Resume") { model.resume() }
                    }
                } else {
                    LabeledContent("Pause capture") {
                        HStack {
                            Button("15 min") { model.pause(minutes: 15) }
                            Button("1 hour") { model.pause(minutes: 60) }
                            Button("Until resumed") { model.pause(minutes: nil) }
                        }
                    }
                }
                LabeledContent("History") {
                    Button("Clear History…", role: .destructive) { model.confirmAndClearHistory() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func lifetimeText(_ minutes: Int) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .short
        return formatter.string(from: TimeInterval(minutes * 60)) ?? "\(minutes)"
    }
}

// MARK: Appearance

private struct AppearanceTab: View {
    let settings: AppSettings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Picker("Style", selection: $settings.pickerStyle) {
                Text("Sticker").tag(AppSettings.PickerStyle.sticker)
                Text("System style").tag(AppSettings.PickerStyle.system)
            }
            .pickerStyle(.segmented)
            LabeledContent("Background tint") {
                HStack {
                    Slider(value: $settings.backgroundTint, in: 0...1)
                        .frame(maxWidth: 220)
                    Text("\(Int((settings.backgroundTint * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 40, alignment: .trailing)
                }
            }
            Toggle("Compact mode by default", isOn: $settings.compactByDefault)
            LabeledContent("Strip height") {
                HStack {
                    Text("\(Int(settings.stripHeight(compact: false))) pt").monospacedDigit().foregroundStyle(
                        .secondary)
                    Button("Reset") { settings.resetStripHeight(compact: false) }
                }
            }
            LabeledContent("Compact strip height") {
                HStack {
                    Text("\(Int(settings.stripHeight(compact: true))) pt").monospacedDigit().foregroundStyle(.secondary)
                    Button("Reset") { settings.resetStripHeight(compact: true) }
                }
            }
            Text("Drag the top edge of the strip to change its height.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}

/// Starts a new copy of the app and quits this one (used to apply a language change).
@MainActor
enum Relauncher {
    static func relaunch() {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}
