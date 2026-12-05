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

    func filtered(_ items: [ClipSummary]) -> [ClipSummary] {
        PickerFilter.apply(query: query, to: items)
    }

    func reset(compact: Bool = false) {
        isCompact = compact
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
