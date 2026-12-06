import AppKit
import SwiftUI

/// What a launch introduces: nothing, the "What's new" window (an update) or the picker step at
/// the end of onboarding (a fresh install).
enum LaunchIntro: Equatable {
    case none
    case whatsNew
    case onboardingStep

    /// Bump with every release whose "What's new" should be shown, and update `WhatsNewView`.
    static let currentRevision = 1

    /// `dbExists` and `launchedBefore` (Sparkle's `SUHasLaunchedBefore`) must be read before this
    /// launch creates either; together they tell an update from a fresh install.
    static func decide(storedRevision: Int?, dbExists: Bool, launchedBefore: Bool, current: Int) -> LaunchIntro {
        if let storedRevision { return storedRevision < current ? .whatsNew : .none }
        return dbExists || launchedBefore ? .whatsNew : .onboardingStep
    }
}

/// The one-time "What's new" window after an update.
@MainActor
final class WhatsNewWindow {
    private var window: NSWindow?
    var onOpenShortcuts: (() -> Void)?

    func show() {
        if window == nil {
            let view = WhatsNewView(
                onOpenShortcuts: { [weak self] in
                    self?.close()
                    self?.onOpenShortcuts?()
                },
                onClose: { [weak self] in self?.close() }
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 380),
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
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func close() {
        window?.close()
    }
}

private struct WhatsNewView: View {
    let onOpenShortcuts: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                Text("What's new in copypasta")
                    .font(.title2.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 10) {
                IntroPoint(
                    symbol: "rectangle.bottomhalf.filled",
                    text: "The strip now spans the whole screen width, even with the Dock on the side.")
                IntroPoint(
                    symbol: "lock.fill",
                    text:
                        "Lock the strip with ⌘L or the lock button to paste several items in a row. Esc or ✕ closes it."
                )
                IntroPoint(symbol: "xmark", text: "A close button (✕) at the right end of the top bar.")
                IntroPoint(
                    symbol: "escape",
                    text:
                        "The first Esc leaves the search and keeps your filter; the second closes. Type to search again."
                )
                IntroPoint(
                    symbol: "keyboard", text: "Every picker shortcut can now be changed in Settings › Shortcuts.")
            }
            HStack {
                Spacer()
                Button("Open Shortcuts Settings", action: onOpenShortcuts)
                Button("OK", action: onClose)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}

/// How the picker works: the last onboarding step for a fresh install.
struct PickerIntroView: View {
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accentColor)
                Text("How the picker works")
                    .font(.title2.weight(.semibold))
            }
            VStack(alignment: .leading, spacing: 10) {
                IntroPoint(
                    symbol: "command",
                    text: "⌃⌘V opens the strip. Pick a card with the arrows or ⌘1–9 and press ↩ to paste it.")
                IntroPoint(
                    symbol: "lock.fill",
                    text:
                        "Lock the strip with ⌘L or the lock button to paste several items in a row. Esc or ✕ closes it."
                )
                IntroPoint(symbol: "escape", text: "The first Esc leaves the search; the second closes the strip.")
                IntroPoint(symbol: "keyboard", text: "Change any shortcut in Settings › Shortcuts.")
            }
            HStack {
                Spacer()
                Button("Done", action: onDone)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}

private struct IntroPoint: View {
    let symbol: String
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .frame(width: 20)
                .foregroundStyle(.secondary)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
