import SwiftUI

/// Marks search matches on cards with a bright yellow marker background and black text,
/// using the same matching rules as `PickerFilter` (ignoring case and diacritics).
enum SearchHighlighter {
    static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    static let marker = Color(red: 1, green: 0.92, blue: 0)

    /// Every range of `query` in `text`.
    static func ranges(of query: String, in text: String) -> [Range<String.Index>] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return [] }
        var result: [Range<String.Index>] = []
        var searchStart = text.startIndex
        while searchStart < text.endIndex,
            let found = text.range(of: needle, options: options, range: searchStart..<text.endIndex)
        {
            result.append(found)
            searchStart = found.upperBound
        }
        return result
    }

    /// When the first match is far into the text, starts the preview shortly before it (with "…")
    /// so the match is visible within the card's few lines.
    static func snippet(_ text: String, query: String, context: Int = 40) -> String {
        guard let first = ranges(of: query, in: text).first else { return text }
        let offset = text.distance(from: text.startIndex, to: first.lowerBound)
        guard offset > context else { return text }
        let start = text.index(first.lowerBound, offsetBy: -context)
        // Begin at a word boundary when one is close.
        let wordStart = text[start..<first.lowerBound].firstIndex(where: \.isWhitespace).map { text.index(after: $0) }
        return "…" + text[(wordStart ?? start)...]
    }

    /// `text` with every match marked.
    static func highlighted(_ text: String, query: String) -> AttributedString {
        var result = AttributedString()
        var cursor = text.startIndex
        for range in ranges(of: query, in: text) {
            result += AttributedString(text[cursor..<range.lowerBound])
            var match = AttributedString(text[range])
            match.backgroundColor = marker
            match.foregroundColor = .black
            result += match
            cursor = range.upperBound
        }
        result += AttributedString(text[cursor...])
        return result
    }

    /// Snippet plus highlight: what a text-like card shows while searching.
    static func preview(_ text: String, query: String) -> AttributedString {
        highlighted(snippet(text, query: query), query: query)
    }
}
