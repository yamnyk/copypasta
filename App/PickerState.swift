import AppKit
import CopypastaCore
import Foundation
import Observation

/// What the open picker shows: the search query, the selection and revealed sensitive cards.
@MainActor
@Observable
final class PickerState {
    var query = ""
    var selectedIndex = 0
    /// Sensitive cards the user revealed with the eye button. Cleared when the picker closes.
    var revealed: Set<UUID> = []
    /// Compact mode for this opening of the picker; starts from the "compact by default" setting.
    var isCompact = false
    /// Shown as a live preview while Settings is open: no clicks, no keys, no paste.
    var isPreview = false
    /// Locked: only Esc, the close button or the open hotkey close the strip; clicks outside and
    /// pastes leave it on screen.
    var isLocked = false
    /// Whether the search field has the keyboard. Esc moves focus from search to the cards.
    var isSearchFocused = true
    /// The configurable shortcuts, for hints and tooltips (kept current by the controller).
    var bindings = PickerBindings.defaults

    func filtered(_ items: [ClipSummary]) -> [ClipSummary] {
        PickerFilter.apply(query: query, to: items)
    }

    func reset(compact: Bool = false, locked: Bool = false) {
        isCompact = compact
        isLocked = locked
        isSearchFocused = true
        isPreview = false
        query = ""
        selectedIndex = 0
        revealed = []
    }
}

/// Search rules: substring, ignoring case and diacritics. Sensitive items never match a query,
/// so searching can't reveal them.
enum PickerFilter {
    static func apply(query: String, to items: [ClipSummary]) -> [ClipSummary] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return items }
        return items.filter { item in
            !item.isSensitive
                && item.previewText.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }
}

/// The picker's open/close rules, kept free of AppKit so they can be tested.
enum PickerFlow {
    enum EscapeResult: Equatable {
        /// Search loses focus, its text (and the filter) stays; focus moves to the cards.
        case unfocusSearch
        case close
    }

    /// Esc, locked or not: first leaves a non-empty search, then closes.
    static func escape(searchFocused: Bool, query: String) -> EscapeResult {
        searchFocused && !query.isEmpty ? .unfocusSearch : .close
    }

    /// Losing key to a click outside closes the strip only when it is not locked.
    static func closesOnClickOutside(locked: Bool) -> Bool { !locked }

    /// After a paste the strip closes, unless it is locked (then it stays on screen, unfocused).
    static func closesAfterPaste(locked: Bool) -> Bool { !locked }

    /// The lock state an opening starts with.
    static func initialLock(remember: Bool, last: Bool) -> Bool { remember && last }

    /// Text typed while the cards have focus goes back to search, unless ⌘ or ⌃ is held.
    static func typedText(_ characters: String?, modifiers: NSEvent.ModifierFlags) -> String? {
        guard modifiers.isDisjoint(with: [.command, .control]), let characters, !characters.isEmpty,
            characters.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) })
        else { return nil }
        // Function keys (arrows, F-keys) arrive as private-use characters.
        if characters.unicodeScalars.contains(where: { (0xF700...0xF8FF).contains($0.value) }) { return nil }
        return characters
    }
}
