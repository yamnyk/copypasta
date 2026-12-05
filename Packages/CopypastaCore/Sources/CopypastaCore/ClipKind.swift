import Foundation

/// The kind of a clipboard item, which decides its card.
public enum ClipKind: String, Codable, Sendable, CaseIterable {
    case text
    case richText
    case image
    case file
    case link
    case color
}

/// Decides the kind of a copy from its pasteboard types and plain text.
public enum ClipClassifier {
    public static func kind(types: Set<String>, plainText: String?) -> ClipKind {
        if types.contains(PasteboardTypes.fileURL) { return .file }
        if types.contains(PasteboardTypes.color) { return .color }
        let hasImage = !types.isDisjoint(with: PasteboardTypes.images)
        if hasImage && plainText == nil { return .image }
        if let text = plainText {
            if types.contains(PasteboardTypes.url) || isSingleURL(text) { return .link }
            if hexColor(in: text) != nil { return .color }
        }
        if types.contains(PasteboardTypes.rtf) || types.contains(PasteboardTypes.rtfd)
            || types.contains(PasteboardTypes.html)
        {
            return .richText
        }
        return .text
    }

    /// True when the whole trimmed text is one web or mail link.
    public static func isSingleURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return false }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else { return false }
        switch scheme {
        case "http", "https":
            return url.host != nil
        case "mailto":
            return trimmed.count > "mailto:".count
        default:
            return false
        }
    }

    /// Returns the normalised `#RRGGBB` or `#RRGGBBAA` form when the whole text is a hex colour.
    public static func hexColor(in text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("#") else { return nil }
        let hex = trimmed.dropFirst()
        guard [3, 6, 8].contains(hex.count), hex.allSatisfy(\.isHexDigit) else { return nil }
        if hex.count == 3 {
            return "#" + hex.map { "\($0)\($0)" }.joined().uppercased()
        }
        return "#" + hex.uppercased()
    }
}
