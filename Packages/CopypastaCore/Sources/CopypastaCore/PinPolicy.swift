import Foundation

/// How many items can be pinned. Pins count toward the history limit but are never pruned, so
/// they may take at most half of it: the rest stays for the normal history.
public enum PinPolicy {
    /// The cap actually enforced: the setting, but never more than half the history limit.
    public static func effectiveCap(setting: Int, historyLimit: Int) -> Int {
        min(min(max(setting, SettingRanges.pinCap.lowerBound), SettingRanges.pinCap.upperBound), historyLimit / 2)
    }

    /// True when one more item can be pinned.
    public static func canPin(pinnedCount: Int, setting: Int, historyLimit: Int) -> Bool {
        pinnedCount < effectiveCap(setting: setting, historyLimit: historyLimit)
    }

    /// A new history limit is refused when the pins already stored would exceed the cap it gives.
    public static func canSetHistoryLimit(_ limit: Int, pinnedCount: Int, setting: Int) -> Bool {
        pinnedCount <= effectiveCap(setting: setting, historyLimit: HistoryLimit.clamp(limit))
    }

    /// A lower pin setting is refused when the pins already stored would exceed it.
    public static func canSetPinCap(_ setting: Int, pinnedCount: Int) -> Bool {
        pinnedCount <= setting
    }

    /// The smallest history limit that still holds `pinnedCount` pins.
    public static func minimumHistoryLimit(pinnedCount: Int) -> Int {
        HistoryLimit.clamp(pinnedCount * 2)
    }

    /// True when changing the pin setting from `old` to `new` must be confirmed first.
    public static func needsWarning(from old: Int, to new: Int) -> Bool {
        new > old && new > SettingRanges.pinCapWarningThreshold
    }
}

/// Which items can be edited, and what an edit turns into.
public enum ClipEditing {
    public enum Failure: Error, Equatable {
        /// Formatted text, images, files and sensitive items can't be edited.
        case notEditable
        /// The new text would make a different kind of item (say, a link edited into prose).
        case kindChanged(from: ClipKind, into: ClipKind)
        /// The new text equals a stored sensitive item; saving would delete that secret.
        case duplicatesSensitive
        case empty
        case notFound
        /// The database or encryption failed.
        case storage(String)
    }

    public static func isEditable(kind: ClipKind, isSensitive: Bool) -> Bool {
        guard !isSensitive else { return false }
        switch kind {
        case .text, .link, .color: return true
        case .richText, .image, .file: return false
        }
    }

    /// The clip an edit stores: plain text only (plus the URL type for links). Fails when the
    /// text is empty or would be classified as a different kind.
    public static func clip(
        text: String, kind: ClipKind, sourceBundleID: String?
    ) -> Result<CapturedClip, Failure> {
        guard isEditable(kind: kind, isSensitive: false) else { return .failure(.notEditable) }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .failure(.empty) }
        let newKind = ClipClassifier.kind(types: [PasteboardTypes.plainText], plainText: text)
        guard newKind == kind else { return .failure(.kindChanged(from: kind, into: newKind)) }
        var representations = [Representation(itemIndex: 0, type: PasteboardTypes.plainText, data: Data(text.utf8))]
        var preview = text
        switch kind {
        case .link:
            let url = text.trimmingCharacters(in: .whitespacesAndNewlines)
            representations.append(Representation(itemIndex: 0, type: PasteboardTypes.url, data: Data(url.utf8)))
        case .color:
            preview = ClipClassifier.hexColor(in: text) ?? text
        default:
            break
        }
        return .success(
            CapturedClip(
                kind: kind,
                representations: representations,
                previewText: String(preview.prefix(5000)),
                thumbnail: nil,
                dedupeContent: Data(text.utf8),
                sourceBundleID: sourceBundleID,
                isSensitive: false
            ))
    }
}
