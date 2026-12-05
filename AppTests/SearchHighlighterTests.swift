import Foundation
import SwiftUI
import Testing

@testable import copypasta

@Suite struct SearchHighlighterTests {
    @Test func findsAllMatchesIgnoringCaseAndAccents() {
        let text = "Café cafe CAFÉ tea"
        #expect(SearchHighlighter.ranges(of: "cafe", in: text).count == 3)
        #expect(SearchHighlighter.ranges(of: "  ", in: text).isEmpty)
        #expect(SearchHighlighter.ranges(of: "xyz", in: text).isEmpty)
    }

    @Test func ukrainianMatches() {
        #expect(SearchHighlighter.ranges(of: "ПРИВІТ", in: "привіт, світе").count == 1)
    }

    @Test func highlightKeepsTextAndMarksMatches() {
        let result = SearchHighlighter.highlighted("one Two three two", query: "two")
        #expect(String(result.characters) == "one Two three two")
        let marked = result.runs.filter { $0.backgroundColor == SearchHighlighter.marker }
        #expect(marked.count == 2)
        #expect(marked.allSatisfy { String(result[$0.range].characters).lowercased() == "two" })
    }

    @Test func noQueryMeansNoMarks() {
        let result = SearchHighlighter.highlighted("plain", query: "")
        #expect(result.runs.allSatisfy { $0.backgroundColor == nil })
    }

    @Test func snippetStartsNearDistantMatch() {
        let text = String(repeating: "word ", count: 60) + "needle at the end"
        let snippet = SearchHighlighter.snippet(text, query: "needle")
        #expect(snippet.hasPrefix("…"))
        #expect(snippet.contains("needle"))
        #expect(snippet.count < 70)
    }

    @Test func snippetKeepsShortTextWhole() {
        #expect(SearchHighlighter.snippet("needle early", query: "needle") == "needle early")
        #expect(SearchHighlighter.snippet("no match here", query: "zzz") == "no match here")
    }
}
