import AppKit
import CopypastaCore
import SwiftUI

/// Shows and hides the picker strip and routes its keys.
@MainActor
final class PickerController {
    private let model: AppModel
    private let state = PickerState()
    private var panel: PickerPanel?
    private var keyMonitor: Any?
    /// Set between Settings closing and the strip becoming key again (see `endPreview`).
    private var isHandingBack = false
    private var handBackObserver: NSObjectProtocol?
    /// Moves the open strip to the display under the mouse.
    private var screenTimer: Timer?
    /// Called when the preview strip moved to another display, so Settings can follow.
    var onPreviewMovedScreen: ((NSScreen) -> Void)?
    /// Watches desktop (Space) switches while the strip is open.
    private var spaceObserver: NSObjectProtocol?
    /// When the last desktop switch happened; losing key around then does not close the strip.
    private var lastSpaceChange = Date.distantPast
    /// The Settings window the preview sits below, to restore that order after a desktop switch.
    private weak var previewAnchor: NSWindow?
    var onOpenSettings: (() -> Void)?

    init(model: AppModel) {
        self.model = model
    }

    var isVisible: Bool { panel?.isVisible ?? false }
    /// The screen the strip is on while visible.
    var screen: NSScreen? { isVisible ? panel?.screen : nil }

    func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        state.reset(compact: model.settings.compactByDefault)
        model.reload()
        let rect = targetFrame()
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if reduceMotion {
            panel.setFrame(rect, display: true)
            panel.alphaValue = 0
        } else {
            panel.setFrame(rect.offsetBy(dx: 0, dy: -rect.height), display: true)
            panel.alphaValue = 1
        }
        // Become key without activating copypasta: the previous app stays frontmost.
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            if reduceMotion {
                panel.animator().alphaValue = 1
            } else {
                panel.animator().setFrame(rect, display: true)
            }
        }
        installKeyMonitor()
        startFollowingMouse()
    }

    func hide() {
        stopFollowingMouse()
        removeKeyMonitor()
        state.isPreview = false
        panel?.allowsMain = false
        panel?.level = .statusBar
        panel?.orderOut(nil)
        state.revealed = []
    }

    // MARK: Live preview while Settings is open

    /// Shows the strip as a live preview behind the Settings window: it follows every setting,
    /// but takes no clicks or keys, so nothing can paste into Settings.
    func showPreview(below window: NSWindow?) {
        removeKeyMonitor()
        if !isVisible {
            state.reset(compact: model.settings.compactByDefault)
            model.reload()
        }
        let panel = self.panel ?? makePanel()
        self.panel = panel
        state.isPreview = true
        previewAnchor = window
        panel.level = .normal
        panel.alphaValue = 1
        panel.setFrame(targetFrame(on: window?.screen), display: true)
        if let window {
            panel.order(.below, relativeTo: window.windowNumber)
        } else {
            panel.orderFront(nil)
        }
        // Main, not key: Settings keeps the keyboard, the strip keeps the active glass look.
        panel.allowsMain = true
        panel.makeMain()
        trackSettingsForPreview()
        startFollowingMouse()
    }

    /// Settings closed: the preview becomes the normal, usable picker. copypasta steps back so the
    /// app the user was in is frontmost again and receives the paste.
    func endPreview() {
        guard state.isPreview, let panel else { return }
        state.isPreview = false
        panel.allowsMain = false
        panel.level = .statusBar
        // Hand the front back to the app the user was in first, then make the strip key. Doing both
        // at once races: the app's activation can take key status from the strip, which closes it.
        isHandingBack = true
        handBackObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.finishHandBack() }
        }
        NSApp.deactivate()
        // If no other app comes forward (nothing else running), finish anyway.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.finishHandBack() }
    }

    private func finishHandBack() {
        guard isHandingBack else { return }
        isHandingBack = false
        if let handBackObserver { NSWorkspace.shared.notificationCenter.removeObserver(handBackObserver) }
        handBackObserver = nil
        guard let panel, panel.isVisible else { return }
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    /// Re-fits the strip when a setting that changes its size moves, for as long as the preview lasts.
    private func trackSettingsForPreview() {
        let settings = model.settings
        withObservationTracking {
            _ = settings.pickerStyle
            _ = settings.compactByDefault
            _ = settings.stripHeight
            _ = settings.compactStripHeight
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.state.isPreview else { return }
                self.state.isCompact = self.model.settings.compactByDefault
                if let panel = self.panel {
                    panel.setFrame(self.targetFrame(on: panel.screen), display: true)
                }
                self.trackSettingsForPreview()
            }
        }
    }

    /// The strip's frame on `screen`, or on the screen under the mouse.
    private func targetFrame(on screen: NSScreen? = nil) -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen =
            screen ?? NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
            ?? NSScreen.screens[0]
        let frame = screen.visibleFrame
        let height = min(model.settings.stripHeight(compact: state.isCompact), frame.height * 0.8)
        return NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: height)
    }

    private func makePanel() -> PickerPanel {
        let panel = PickerPanel(contentRect: targetFrame())
        let view = PickerView(
            model: model,
            state: state,
            onPaste: { [weak self] item, plain in self?.paste(item, plainText: plain) },
            onResize: { [weak self] delta in self?.resize(by: delta) },
            onToggleCompact: { [weak self] in
                guard let self else { return }
                self.setCompact(!self.state.isCompact)
            },
            onOpenSettings: { [weak self] in
                // Settings turns the strip into a live preview; it is not hidden.
                self?.onOpenSettings?()
            }
        )
        panel.contentView = NSHostingView(rootView: view)
        panel.onResignKey = { [weak self] in
            guard let self, !self.state.isPreview, !self.isHandingBack else { return }
            self.resignedKey()
        }
        return panel
    }

    private func resize(by delta: CGFloat) {
        guard let panel else { return }
        let range = AppSettings.stripHeightRange(compact: state.isCompact, style: model.settings.pickerStyle)
        let height = min(max(panel.frame.height + delta, range.lowerBound), range.upperBound)
        var frame = panel.frame
        frame.size.height = height
        panel.setFrame(frame, display: true)
        model.settings.setStripHeight(height, compact: state.isCompact)
    }

    /// Sets compact mode for this opening only and animates the strip to that mode's height.
    private func setCompact(_ compact: Bool) {
        guard state.isCompact != compact else { return }
        state.isCompact = compact
        guard let panel else { return }
        let rect = targetFrame(on: panel.screen)
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.setFrame(rect, display: true)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(rect, display: true)
        }
    }

    // MARK: Keys

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = Int(event.keyCode)
            let modifiers = event.modifierFlags
            let handled = MainActor.assumeIsolated {
                guard let self, self.isVisible else { return false }
                return self.handle(keyCode: keyCode, modifiers: modifiers)
            }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the key was handled here (and must not reach the search field).
    private func handle(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard let action = PickerKey.action(keyCode: keyCode, modifiers: modifiers) else {
            return false
        }
        let items = state.filtered(model.items)
        switch action {
        case .previous, .next, .select:
            moveSelection(action, count: items.count)
        case .paste(let plain):
            if items.indices.contains(state.selectedIndex) { paste(items[state.selectedIndex], plainText: plain) }
        case .delete:
            if items.indices.contains(state.selectedIndex) {
                model.delete(items[state.selectedIndex])
                state.selectedIndex = min(state.selectedIndex, max(state.filtered(model.items).count - 1, 0))
            }
        case .compact(let compact):
            setCompact(compact)
        case .escape:
            if state.query.isEmpty {
                hide()
            } else {
                state.query = ""
                state.selectedIndex = 0
            }
        }
        return true
    }

    private func moveSelection(_ action: PickerKey, count: Int) {
        switch action {
        case .previous:
            state.selectedIndex = max(0, state.selectedIndex - 1)
        case .next:
            state.selectedIndex = min(max(count - 1, 0), state.selectedIndex + 1)
        case .select(let index) where index < count:
            state.selectedIndex = index
        default:
            break
        }
    }

    private func paste(_ item: ClipSummary, plainText: Bool) {
        guard !state.isPreview else { return }
        hide()
        // Let the window server finish hiding the panel before posting ⌘V.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.model.paste(item, plainText: plainText)
        }
    }
}

// MARK: Following the mouse across displays

extension PickerController {
    private func startFollowingMouse() {
        stopFollowingMouse()
        screenTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.followMouse() }
        }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.spaceChanged() }
        }
    }

    private func stopFollowingMouse() {
        screenTimer?.invalidate()
        screenTimer = nil
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
        spaceObserver = nil
    }

    /// The user switched desktops: the strip is on every Space, so bring its focus back.
    /// The user switched desktops: hide the strip and show it again on the new desktop, focused
    /// (or below Settings during the preview).
    private func spaceChanged() {
        lastSpaceChange = Date()
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        if state.isPreview {
            if let anchor = previewAnchor {
                panel.order(.below, relativeTo: anchor.windowNumber)
            } else {
                panel.orderFront(nil)
            }
        } else {
            panel.makeKeyAndOrderFront(nil)
        }
    }

    /// Losing key closes the strip when it comes from a click outside (a mouse button is down).
    /// Without a click it is likely a desktop switch (swipe, ⌃←/→), announced only after the
    /// animation: wait for it, and close only if no switch came and the strip is still not key.
    fileprivate func resignedKey() {
        if NSEvent.pressedMouseButtons != 0 {
            hide()
            return
        }
        let resignedAt = Date()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, let panel = self.panel, panel.isVisible, !panel.isKeyWindow,
                !self.state.isPreview, !self.isHandingBack
            else { return }
            // A switch shortly before losing key, or any time after it, keeps the strip.
            if self.lastSpaceChange > resignedAt.addingTimeInterval(-0.6) {
                panel.makeKeyAndOrderFront(nil)
            } else {
                self.hide()
            }
        }
    }

    private func followMouse() {
        guard let panel, panel.isVisible else { return }
        let mouse = NSEvent.mouseLocation
        guard let mouseScreen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }),
            mouseScreen != panel.screen
        else { return }
        panel.setFrame(targetFrame(on: mouseScreen), display: true)
        if state.isPreview { onPreviewMovedScreen?(mouseScreen) }
    }
}
