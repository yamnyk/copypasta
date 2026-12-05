import Testing

@testable import CopypastaCore

@Suite struct ClassifierTests {
    @Test func fileURLWins() {
        #expect(
            ClipClassifier.kind(types: [PasteboardTypes.fileURL, PasteboardTypes.plainText], plainText: "a") == .file)
    }

    @Test func imageWithoutText() {
        #expect(ClipClassifier.kind(types: ["public.png"], plainText: nil) == .image)
    }

    @Test func imageWithTextIsText() {
        #expect(ClipClassifier.kind(types: ["public.png", PasteboardTypes.plainText], plainText: "caption") == .text)
    }

    @Test func singleLink() {
        #expect(
            ClipClassifier.kind(types: [PasteboardTypes.plainText], plainText: " https://example.com/a?b=1 ") == .link)
        #expect(ClipClassifier.kind(types: [PasteboardTypes.plainText], plainText: "see https://example.com") == .text)
        #expect(ClipClassifier.kind(types: [PasteboardTypes.plainText], plainText: "mailto:a@b.c") == .link)
    }

    @Test func hexColors() {
        #expect(ClipClassifier.hexColor(in: "#fa0") == "#FFAA00")
        #expect(ClipClassifier.hexColor(in: "#12ab34") == "#12AB34")
        #expect(ClipClassifier.hexColor(in: "12ab34") == nil)
        #expect(ClipClassifier.hexColor(in: "#12ab3") == nil)
        #expect(ClipClassifier.kind(types: [PasteboardTypes.plainText], plainText: "#336699") == .color)
        #expect(ClipClassifier.kind(types: [PasteboardTypes.color], plainText: nil) == .color)
    }

    @Test func richText() {
        #expect(
            ClipClassifier.kind(types: [PasteboardTypes.rtf, PasteboardTypes.plainText], plainText: "hi") == .richText)
        #expect(ClipClassifier.kind(types: [PasteboardTypes.plainText], plainText: "hi") == .text)
    }
}
