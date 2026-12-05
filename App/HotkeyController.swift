import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Opens or closes the picker. Default ⌃⌘V; changeable in Settings (step 6).
    static let togglePicker = Self("togglePicker", default: .init(.v, modifiers: [.command, .control]))
}

/// Owns the global hotkey registration.
@MainActor
final class HotkeyController {
    var onTogglePicker: (() -> Void)?

    init() {
        KeyboardShortcuts.onKeyUp(for: .togglePicker) { [weak self] in
            self?.onTogglePicker?()
        }
    }
}
