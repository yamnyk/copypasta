import CopypastaCore
import KeyboardShortcuts
import SwiftUI

/// Entry point. copypasta lives in the menu bar only (LSUIElement), with no Dock icon.
@main
struct CopypastaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // Ukrainian is the default UI language unless the user picked another in Settings.
        AppSettings.applyLaunchLanguage()
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContent(appDelegate: appDelegate)
        } label: {
            // Not a template image: the asset has its own light (black) and dark (white) variants.
            Image("MenuBarIcon")
                .renderingMode(.original)
                .accessibilityLabel(AppIdentity.name)
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct MenuContent: View {
    let appDelegate: AppDelegate

    var body: some View {
        let settings = appDelegate.model.settings
        Button(openHistoryTitle) { appDelegate.picker.show() }
        Divider()
        if settings.isPaused {
            Button("Resume capture") { appDelegate.model.resume() }
        } else {
            Menu("Pause capture") {
                Button("For 15 minutes") { appDelegate.model.pause(minutes: 15) }
                Button("For 1 hour") { appDelegate.model.pause(minutes: 60) }
                Button("Until resumed") { appDelegate.model.pause(minutes: nil) }
            }
        }
        Button("Clear history…") { appDelegate.model.confirmAndClearHistory() }
        if !Paster.isTrusted {
            Button("Grant Accessibility access…") { appDelegate.onboarding.show() }
        }
        Divider()
        Button("Settings…") { appDelegate.settingsWindow.show(on: appDelegate.picker.screen) }
            .keyboardShortcut(",")
        Button("Check for updates…") { appDelegate.updater.checkForUpdates() }
        Button("What's new") { appDelegate.showWhatsNew() }
        Divider()
        Button("Quit copypasta") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private var openHistoryTitle: String {
        let shortcut = KeyboardShortcuts.getShortcut(for: .togglePicker).map { "  \($0.description)" } ?? ""
        return String(localized: "Open history") + shortcut
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model: AppModel
    let picker: PickerController
    let onboarding = AccessibilityOnboarding()
    let updater: Updater
    private let whatsNew = WhatsNewWindow()
    /// Decided before the updater starts and the history is created (both mark a launch).
    private let launchIntro: LaunchIntro
    private let hotkey = HotkeyController()
    private let toast = ToastController()
    let settingsWindow: SettingsWindowController

    override init() {
        let settings = AppSettings()
        launchIntro = LaunchIntro.decide(
            storedRevision: settings.whatsNewRevision,
            dbExists: AppModel.databaseExists,
            launchedBefore: UserDefaults.standard.bool(forKey: "SUHasLaunchedBefore"),
            current: LaunchIntro.currentRevision
        )
        updater = Updater()
        let model = AppModel(settings: settings)
        self.model = model
        picker = PickerController(model: model)
        settingsWindow = SettingsWindowController(model: model)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Sticker.registerFonts()
        model.onToast = { [weak self] message in self?.toast.show(message) }
        model.start()
        hotkey.onTogglePicker = { [weak self] in self?.picker.toggle() }
        picker.onOpenSettings = { [weak self] in
            guard let self else { return }
            self.settingsWindow.show(on: self.picker.screen)
        }
        whatsNew.onOpenShortcuts = { [weak self] in
            guard let self else { return }
            self.settingsWindow.show(on: self.picker.screen, tab: .shortcuts)
        }
        settingsWindow.onShow = { [weak self] window in self?.picker.showPreview(below: window) }
        settingsWindow.onClose = { [weak self] in self?.picker.endPreview() }
        picker.onPreviewMovedScreen = { [weak self] screen in self?.settingsWindow.move(to: screen) }
        showLaunchIntro()
    }

    /// Opens "What's new" from the menu bar, with every release.
    func showWhatsNew() {
        whatsNew.show()
    }

    private func showLaunchIntro() {
        let settings = model.settings
        switch launchIntro {
        case .none:
            break
        case .whatsNew:
            break
        case .onboardingStep:
            settings.pickerIntroPending = true
        }
        if launchIntro != .none { settings.whatsNewRevision = LaunchIntro.currentRevision }
        onboarding.showsPickerIntro = settings.pickerIntroPending
        onboarding.onPickerIntroDone = { settings.pickerIntroPending = false }
        // One window at a time: onboarding opens after "What's new" is closed.
        let steps = IntroSequence.steps(intro: launchIntro, needsOnboarding: onboarding.isNeeded)
        if steps.first == .whatsNew {
            if steps.contains(.onboarding) {
                whatsNew.onClosed = { [weak self] in self?.onboarding.showIfNeeded() }
            }
            whatsNew.show()
        } else if steps.first == .onboarding {
            onboarding.show()
        }
    }
}
