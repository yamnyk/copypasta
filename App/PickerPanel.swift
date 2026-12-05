import AppKit

/// Floating strip that never activates copypasta, so the previous app stays frontmost
/// and the synthetic ⌘V lands there (see the design brief; Maccy #144).
final class PickerPanel: NSPanel {
    var onResignKey: (() -> Void)?
    /// True during the Settings preview: the strip becomes the main window (Settings stays key) so
    /// its Liquid Glass keeps the active look instead of the lighter inactive one.
    var allowsMain = false

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        // On one Space at a time: on a desktop switch the controller hides it and shows it again,
        // focused, on the new desktop (see `PickerController.spaceChanged`).
        collectionBehavior = [.auxiliary, .stationary, .moveToActiveSpace, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isMovable = false
        backgroundColor = .clear
        hasShadow = true
        isOpaque = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { allowsMain }

    override func resignKey() {
        super.resignKey()
        // Clicking outside closes the picker.
        onResignKey?()
    }
}
