import CryptoKit
import Foundation
import Testing

@testable import CopypastaCore

@Suite struct ItemStoreTests {
    private func clip(_ text: String, sensitive: Bool = false) -> CapturedClip {
        CapturedClip(
            kind: .text,
            representations: [Representation(itemIndex: 0, type: PasteboardTypes.plainText, data: Data(text.utf8))],
            previewText: text,
            thumbnail: nil,
            dedupeContent: Data(text.utf8),
            sourceBundleID: "com.apple.TextEdit",
            isSensitive: sensitive
        )
    }

    private func store() throws -> ItemStore {
        try ItemStore(path: nil, key: SymmetricKey(size: .bits256))
    }

    @Test func roundTrip() throws {
        let store = try store()
        let id = try store.add(clip("hello"), now: Date(), limit: 50, sensitiveLifetimeMinutes: 30)
        let items = try store.summaries()
        #expect(items.map(\.previewText) == ["hello"])
        #expect(try store.representations(for: id).first?.data == Data("hello".utf8))
    }

    @Test func duplicateMovesToFront() throws {
        let store = try store()
        let base = Date(timeIntervalSince1970: 1000)
        let first = try store.add(clip("a"), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        try store.add(clip("b"), now: base.addingTimeInterval(1), limit: 50, sensitiveLifetimeMinutes: 30)
        let again = try store.add(clip("a"), now: base.addingTimeInterval(2), limit: 50, sensitiveLifetimeMinutes: 30)
        #expect(first == again)
        #expect(try store.summaries().map(\.previewText) == ["a", "b"])
    }

    @Test func pruneKeepsNewest() throws {
        let store = try store()
        let base = Date(timeIntervalSince1970: 1000)
        for index in 0..<5 {
            try store.add(
                clip("\(index)"), now: base.addingTimeInterval(Double(index)), limit: 3, sensitiveLifetimeMinutes: 30)
        }
        #expect(try store.summaries().map(\.previewText) == ["4", "3", "2"])
        try store.prune(limit: 1)
        #expect(try store.count() == 1)
    }

    @Test func sensitiveExpires() throws {
        let store = try store()
        let base = Date(timeIntervalSince1970: 1000)
        let secret = try store.add(clip("pw", sensitive: true), now: base, limit: 50, sensitiveLifetimeMinutes: 1)
        try store.add(clip("normal"), now: base, limit: 50, sensitiveLifetimeMinutes: 1)
        #expect(try store.summaries().first { $0.id == secret }?.expiresAt == base.addingTimeInterval(60))
        #expect(try store.deleteExpired(now: base.addingTimeInterval(59)).isEmpty)
        #expect(try store.deleteExpired(now: base.addingTimeInterval(60)) == [secret])
        #expect(try store.summaries().map(\.previewText) == ["normal"])
    }

    @Test func touchMovesToFront() throws {
        let store = try store()
        let base = Date(timeIntervalSince1970: 1000)
        let older = try store.add(clip("old"), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        try store.add(clip("new"), now: base.addingTimeInterval(1), limit: 50, sensitiveLifetimeMinutes: 30)
        try store.touch(id: older, now: base.addingTimeInterval(2))
        #expect(try store.summaries().first?.id == older)
    }

    @Test func fileHoldsNoPlaintext() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let path = dir.appendingPathComponent("history.sqlite").path
        let marker = "TOP-SECRET-CANARY-1234567890"
        do {
            let store = try ItemStore(path: path, key: SymmetricKey(size: .bits256))
            try store.add(clip(marker), now: Date(), limit: 50, sensitiveLifetimeMinutes: 30)
        }
        var bytes = Data()
        for file in try FileManager.default.contentsOfDirectory(atPath: dir.path) {
            bytes.append(try Data(contentsOf: dir.appendingPathComponent(file)))
        }
        #expect(bytes.range(of: Data(marker.utf8)) == nil)
    }

    @Test func wrongKeyCannotRead() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let path = dir.appendingPathComponent("history.sqlite").path
        try ItemStore(path: path, key: SymmetricKey(size: .bits256)).add(
            clip("x"), now: Date(), limit: 50, sensitiveLifetimeMinutes: 30)
        #expect(throws: (any Error).self) { try ItemStore(path: path, key: SymmetricKey(size: .bits256)).summaries() }
    }
}
