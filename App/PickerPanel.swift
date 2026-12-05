import AppKit

/// Floating strip that never activates copypasta, so the previous app stays frontmost
/// and the synthetic ⌘V lands there (see the design brief; Maccy #144).
final class PickerPanel: NSPanel {
    /// Key presses the panel handles itself; SwiftUI content gets everything else.
    var onKeyDown: ((NSEvent) -> Bool)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.auxiliary, .stationary, .moveToActiveSpace, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isMovable = false
        backgroundColor = .clear
        hasShadow = true
        isOpaque = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func keyDown(with event: NSEvent) {
        if onKeyDown?(event) == true { return }
        super.keyDown(with: event)
    }

    override func resignKey() {
        super.resignKey()
        // Clicking outside closes the picker.
        orderOut(nil)
    }
}
