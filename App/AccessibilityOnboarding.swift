import AppKit
import SwiftUI

/// The window shown at launch when copypasta lacks Accessibility access. It explains why access is
/// needed, opens the right System Settings pane, and updates by itself once access is granted.
@MainActor
final class AccessibilityOnboarding {
    private var window: NSWindow?
    private let model = AccessibilityOnboardingModel()
    /// Fresh install: after access is granted, one more step explains the picker.
    var showsPickerIntro: Bool {
        get { model.showsPickerIntro }
        set { model.showsPickerIntro = newValue }
    }
    /// Called once the picker step was shown and dismissed.
    var onPickerIntroDone: (() -> Void)?

    /// Shows the window if access is missing, or if a fresh install still owes the picker step.
    func showIfNeeded() {
        guard !Paster.isTrusted || showsPickerIntro else { return }
        show()
    }

    func show() {
        if window == nil {
            let view = AccessibilityOnboardingView(
                model: model,
                onClose: { [weak self] in self?.close() },
                onPickerIntroDone: { [weak self] in
                    self?.model.showsPickerIntro = false
                    self?.close()
                    self?.onPickerIntroDone?()
                }
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 360),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "copypasta"
            window.contentView = NSHostingView(rootView: view)
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        // Access is already there (e.g. a reinstall): go straight to the picker step.
        if Paster.isTrusted && model.showsPickerIntro { model.isOnPickerIntro = true }
        model.startPolling()
        // A menu bar app has to activate itself, or the window opens behind other apps.
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func close() {
        model.stopPolling()
        window?.close()
    }
}

@MainActor
@Observable
final class AccessibilityOnboardingModel {
    private(set) var isGranted = Paster.isTrusted
    var showsPickerIntro = false
    /// On the picker step (after "Next").
    var isOnPickerIntro = false
    private var timer: Timer?

    func startPolling() {
        stopPolling()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.isGranted = Paster.isTrusted }
        }
    }

    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    /// Registers copypasta in the Accessibility list, then opens that pane of System Settings.
    func openSettings() {
        Paster.requestAccess()
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: pane) {
            NSWorkspace.shared.open(url)
        }
    }
}

private struct AccessibilityOnboardingView: View {
    @Bindable var model: AccessibilityOnboardingModel
    let onClose: () -> Void
    let onPickerIntroDone: () -> Void

    var body: some View {
        if model.isOnPickerIntro {
            PickerIntroView(onDone: onPickerIntroDone)
        } else {
            accessStep
        }
    }

    private var accessStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "hand.raised.square.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                Text("copypasta needs Accessibility access")
                    .font(.title2.weight(.semibold))
            }

            Text(
                "To paste the card you pick straight into the app you were using, copypasta has to press ⌘V for you. macOS only allows that with Accessibility access."
            )
            .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 8) {
                step(1, "Click Open System Settings below.")
                step(2, "In the Accessibility list, turn on copypasta. Confirm with your password or Touch ID.")
                step(3, "Come back here. This window updates by itself.")
            }

            Text(
                "If copypasta is already on but nothing changes, select it, remove it with −, and click Open System Settings again."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            statusLine

            HStack {
                Spacer()
                if model.isGranted && model.showsPickerIntro {
                    Button("Next") { model.isOnPickerIntro = true }
                        .keyboardShortcut(.defaultAction)
                } else if model.isGranted {
                    Button("Done", action: onClose)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Later", action: onClose)
                        .keyboardShortcut(.cancelAction)
                    Button("Open System Settings") { model.openSettings() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
    }

    private var statusLine: some View {
        HStack(spacing: 6) {
            Image(systemName: model.isGranted ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(model.isGranted ? Color.green : Color.red)
            Text(model.isGranted ? "Access granted ✓" : "Access not granted yet")
                .font(.callout.weight(.medium))
        }
        .accessibilityElement(children: .combine)
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).").monospacedDigit().foregroundStyle(.secondary)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
