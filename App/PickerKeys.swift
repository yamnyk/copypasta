import AppKit
import Carbon.HIToolbox

/// Maps key presses in the open picker to actions. Matching uses key codes, so ⌘1–9 work with
/// any keyboard layout (Ukrainian included).
enum PickerKey: Equatable {
    case previous
    case next
    case paste(plainText: Bool)
    case select(index: Int)
    case delete
    case escape

    private static let digitKeyCodes = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]

    /// Returns nil for keys the search field should get.
    static func action(keyCode: Int, modifiers: NSEvent.ModifierFlags) -> PickerKey? {
        let mods = modifiers.intersection([.command, .shift, .option, .control])
        switch keyCode {
        case kVK_LeftArrow, kVK_UpArrow: return .previous
        case kVK_RightArrow, kVK_DownArrow: return .next
        case kVK_Return, kVK_ANSI_KeypadEnter: return .paste(plainText: mods.contains(.shift))
        case kVK_Escape: return .escape
        case kVK_Delete where mods == .command: return .delete
        default: break
        }
        if mods == .command, let index = digitKeyCodes.firstIndex(of: keyCode) {
            return .select(index: index)
        }
        return nil
    }
}
