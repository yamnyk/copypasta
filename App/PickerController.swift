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
    var onOpenSettings: (() -> Void)?

    init(model: AppModel) {
        self.model = model
    }

    var isVisible: Bool { panel?.isVisible ?? false }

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
    }

    func hide() {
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
    }

    /// Settings closed: the preview becomes the normal, usable picker. copypasta steps back so the
    /// app the user was in is frontmost again and receives the paste.
    func endPreview() {
        guard state.isPreview, let panel else { return }
        state.isPreview = false
        panel.allowsMain = false
        panel.level = .statusBar
        NSApp.deactivate()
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
            guard let self, !self.state.isPreview else { return }
            self.hide()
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
