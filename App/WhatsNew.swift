import AppKit
import SwiftUI

/// What a launch introduces: nothing, the "What's new" window (an update) or the picker step at
/// the end of onboarding (a fresh install).
enum LaunchIntro: Equatable {
    case none
    case whatsNew
    case onboardingStep

    /// Bump with every release whose "What's new" should be shown, and update `WhatsNewView`.
    static let currentRevision = 2

    /// `dbExists` and `launchedBefore` (Sparkle's `SUHasLaunchedBefore`) must be read before this
    /// launch creates either; together they tell an update from a fresh install.
    static func decide(storedRevision: Int?, dbExists: Bool, launchedBefore: Bool, current: Int) -> LaunchIntro {
        if let storedRevision { return storedRevision < current ? .whatsNew : .none }
        return dbExists || launchedBefore ? .whatsNew : .onboardingStep
    }
}

/// Launch-time intro windows that must stay until the user dismisses them. A menu bar app that
/// opens a normal window while it launches can lose activation to the app in front a moment
/// later, and the window then drops behind that app (it seemed to vanish after about 0.4 s).
/// So the window floats above other windows until it is closed, is ordered front regardless of
/// activation, and is brought front again once launching has settled.
@MainActor
enum IntroWindow {
    static func make(width: CGFloat, height: CGFloat, rootView: some View) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "copypasta"
        window.contentView = NSHostingView(rootView: rootView)
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.center()
        return window
    }

    static func present(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.orderFrontRegardless()
        window.makeKey()
        // Launch activation can be taken back by the frontmost app; try once more after it settles.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard window.isVisible else { return }
            NSApp.activate(ignoringOtherApps: true)
            window.orderFrontRegardless()
            window.makeKey()
        }
    }
}

/// The order intro windows open in at launch: never stacked, the next one after the first closes.
enum IntroSequence: Equatable {
    case whatsNew
    case onboarding

    static func steps(intro: LaunchIntro, needsOnboarding: Bool) -> [IntroSequence] {
        var steps: [IntroSequence] = []
        if intro == .whatsNew { steps.append(.whatsNew) }
        if needsOnboarding { steps.append(.onboarding) }
        return steps
    }
}

/// The "What's new" window: shown once after an update, and any time from the menu bar.
@MainActor
final class WhatsNewWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    var onOpenShortcuts: (() -> Void)?
    /// Called once each time the window closes (by a button or the title bar).
    var onClosed: (() -> Void)?

    func show() {
        if window == nil {
            let view = WhatsNewView(
                onOpenShortcuts: { [weak self] in
                    self?.close()
                    self?.onOpenShortcuts?()
                },
                onClose: { [weak self] in self?.close() }
            )
            let window = IntroWindow.make(width: 480, height: 520, rootView: view)
            window.delegate = self
            self.window = window
        }
        if let window { IntroWindow.present(window) }
    }

    private func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        let closed = onClosed
        onClosed = nil
        closed?()
    }
}

/// One release in "What's new".
struct ReleaseNotes: Identifiable {
    let version: String
    /// `LaunchIntro` revision the release introduced.
    let revision: Int
    let points: [(symbol: String, text: LocalizedStringKey)]

    var id: String { version }

    /// Every release, newest first. Add new releases at the top and bump `LaunchIntro.currentRevision`.
    @MainActor static let all: [ReleaseNotes] = [
        ReleaseNotes(
            version: "0.2.0", revision: 2,
            points: [
                (
                    "pin.fill",
                    "Pin a card with ⌘P, the pin button or a right-click. Pinned cards stay first, with a folded corner, until you unpin them."
                ),
                (
                    "number",
                    "Up to 5 pins by default (1–9 in Settings › General), and never more than half the history size. Clear history keeps them."
                ),
                (
                    "pencil",
                    "Edit text, links and colours with ⌘E or a right-click: ⌘↩ saves, Esc cancels. Formatted text, images, files and sensitive items can't be edited."
                ),
                ("sparkles", "What's new is now in the menu bar any time."),
            ]),
        ReleaseNotes(
            version: "0.1.1", revision: 1,
            points: [
                (
                    "rectangle.bottomhalf.filled",
                    "The strip now spans the whole screen width, even with the Dock on the side."
                ),
                (
                    "lock.fill",
                    "Lock the strip with ⌘L or the lock button to paste several items in a row. Esc or ✕ closes it."
                ),
                ("xmark", "A close button (✕) at the right end of the top bar."),
                (
                    "escape",
                    "The first Esc leaves the search and keeps your filter; the second closes. Type to search again."
                ),
                ("keyboard", "Every picker shortcut can now be changed in Settings › Shortcuts."),
            ]),
        ReleaseNotes(
            version: "0.1.0", revision: 0,
            points: [
                (
                    "command",
                    "⌃⌘V opens a strip of cards at the bottom of the screen; pick one and it pastes into the app you were in."
                ),
                ("lock.shield", "Every copy is saved to an encrypted local history (10 to 500 items)."),
                (
                    "star.fill",
                    "Copies from password managers are masked and deleted after use or when their time runs out."
                ),
                ("paintpalette", "Sticker or System style, compact mode and a Ukrainian or English interface."),
            ]),
    ]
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
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(ReleaseNotes.all) { release in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(verbatim: release.version)
                                .font(.headline.monospacedDigit())
                            ForEach(Array(release.points.enumerated()), id: \.offset) { _, point in
                                IntroPoint(symbol: point.symbol, text: point.text)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button("Open Shortcuts Settings", action: onOpenShortcuts)
                Button("OK", action: onClose)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480, height: 520)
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
                IntroPoint(
                    symbol: "pin.fill",
                    text:
                        "Pin a card with ⌘P to keep it first until you unpin it. Edit text, links and colours with ⌘E."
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
