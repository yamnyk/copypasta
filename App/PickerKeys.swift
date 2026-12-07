import AppKit
import Carbon.HIToolbox

/// Maps key presses in the open picker to actions. Matching uses key codes, so the shortcuts work
/// with any keyboard layout (Ukrainian included). Arrows, ↩ and Esc are fixed; everything else
/// follows `PickerBindings` (Settings > Shortcuts).
enum PickerKey: Equatable {
    case previous
    case next
    case paste(plainText: Bool)
    case select(index: Int)
    case delete
    case escape
    /// Compact on (default ⌘−) or off (default ⌘=, also ⌘+).
    case compact(Bool)
    case lock
    case pin
    case edit

    /// Returns nil for keys the search field should get.
    static func action(
        keyCode: Int, modifiers: NSEvent.ModifierFlags, bindings: PickerBindings = .defaults
    ) -> PickerKey? {
        let combo = KeyCombo(keyCode: keyCode, modifiers: modifiers)
        if let action = bindings.action(for: combo) { return configured(action) }
        if let index = bindings.digitIndex(for: combo) { return .select(index: index) }
        return fixed(keyCode: keyCode)
    }

    private static func configured(_ action: PickerBindings.Action) -> PickerKey {
        switch action {
        case .pastePlain: .paste(plainText: true)
        case .lock: .lock
        case .compactOn: .compact(true)
        case .compactOff: .compact(false)
        case .delete: .delete
        case .pin: .pin
        case .edit: .edit
        }
    }

    /// Arrows, ↩ and Esc: not configurable.
    private static func fixed(keyCode: Int) -> PickerKey? {
        switch keyCode {
        case kVK_LeftArrow, kVK_UpArrow: .previous
        case kVK_RightArrow, kVK_DownArrow: .next
        case kVK_Return, kVK_ANSI_KeypadEnter: .paste(plainText: false)
        case kVK_Escape: .escape
        default: nil
        }
    }
}
