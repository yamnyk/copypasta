import CryptoKit
import Foundation
import GRDB
import Testing

@testable import CopypastaCore

@Suite struct PinAndEditTests {
    private let base = Date(timeIntervalSince1970: 1000)

    private func clip(_ text: String, kind: ClipKind = .text, sensitive: Bool = false) -> CapturedClip {
        CapturedClip(
            kind: kind,
            representations: [Representation(itemIndex: 0, type: PasteboardTypes.plainText, data: Data(text.utf8))],
            previewText: text,
            thumbnail: nil,
            dedupeContent: Data(text.utf8),
            sourceBundleID: nil,
            isSensitive: sensitive
        )
    }

    private func store() throws -> ItemStore { try ItemStore(path: nil, key: SymmetricKey(size: .bits256)) }

    @discardableResult
    private func add(_ store: ItemStore, _ text: String, at offset: Double, limit: Int = 50) throws -> UUID {
        try store.add(clip(text), now: base.addingTimeInterval(offset), limit: limit, sensitiveLifetimeMinutes: 30)
    }

    // MARK: Pins

    @Test func pinsComeFirstNewestPinFirst() throws {
        let store = try store()
        let first = try add(store, "a", at: 0)
        let second = try add(store, "b", at: 1)
        try add(store, "c", at: 2)
        try store.pin(id: first, now: base.addingTimeInterval(10))
        try store.pin(id: second, now: base.addingTimeInterval(11))
        #expect(try store.summaries().map(\.previewText) == ["b", "a", "c"])
        #expect(try store.summaries().prefix(2).allSatisfy(\.isPinned))
        try store.unpin(id: second, now: base.addingTimeInterval(12), sensitiveLifetimeMinutes: 30)
        #expect(try store.summaries().map(\.previewText) == ["a", "c", "b"])
    }

    @Test func recopyKeepsPinAndSlot() throws {
        let store = try store()
        let first = try add(store, "a", at: 0)
        let second = try add(store, "b", at: 1)
        try store.pin(id: first, now: base.addingTimeInterval(5))
        try store.pin(id: second, now: base.addingTimeInterval(6))
        try add(store, "a", at: 7)
        let items = try store.summaries()
        #expect(items.map(\.previewText) == ["b", "a"])
        #expect(items[1].pinnedAt == base.addingTimeInterval(5))
    }

    @Test func pinsAreNeverPrunedButCount() throws {
        let store = try store()
        let first = try add(store, "a", at: 0, limit: 4)
        let second = try add(store, "b", at: 1, limit: 4)
        try store.pin(id: first, now: base)
        try store.pin(id: second, now: base)
        for index in 0..<5 { try add(store, "n\(index)", at: Double(10 + index), limit: 4) }
        let items = try store.summaries()
        #expect(items.count == 4)
        #expect(items.map(\.previewText) == ["b", "a", "n4", "n3"])
        try store.prune(limit: 1)
        #expect(try store.summaries().map(\.previewText) == ["b", "a"])
    }

    @Test func clearKeepsPins() throws {
        let store = try store()
        let first = try add(store, "a", at: 0)
        try add(store, "b", at: 1)
        try store.pin(id: first, now: base)
        try store.deleteUnpinned()
        #expect(try store.summaries().map(\.previewText) == ["a"])
        #expect(try store.pinnedCount() == 1)
    }

    @Test func pinPausesSensitiveExpiryAndUnpinRestartsIt() throws {
        let store = try store()
        let secret = try store.add(clip("pw", sensitive: true), now: base, limit: 50, sensitiveLifetimeMinutes: 1)
        try store.pin(id: secret, now: base.addingTimeInterval(10))
        #expect(try store.summaries().first?.expiresAt == nil)
        #expect(try store.deleteExpired(now: base.addingTimeInterval(10_000)).isEmpty)
        // Copying the secret again keeps the expiry paused.
        try store.add(
            clip("pw", sensitive: true), now: base.addingTimeInterval(20), limit: 50, sensitiveLifetimeMinutes: 1)
        #expect(try store.summaries().first?.expiresAt == nil)
        let unpinnedAt = base.addingTimeInterval(20_000)
        try store.unpin(id: secret, now: unpinnedAt, sensitiveLifetimeMinutes: 1)
        #expect(try store.summaries().first?.expiresAt == unpinnedAt.addingTimeInterval(60))
        #expect(try store.deleteExpired(now: unpinnedAt.addingTimeInterval(60)) == [secret])
    }

    @Test func unpinningNormalItemSetsNoExpiry() throws {
        let store = try store()
        let first = try add(store, "a", at: 0)
        try store.pin(id: first, now: base)
        try store.unpin(id: first, now: base, sensitiveLifetimeMinutes: 1)
        #expect(try store.summaries().first?.expiresAt == nil)
    }

    // MARK: Policy

    @Test func effectiveCapIsHalfTheLimitAtMost() {
        #expect(PinPolicy.effectiveCap(setting: 5, historyLimit: 50) == 5)
        #expect(PinPolicy.effectiveCap(setting: 9, historyLimit: 50) == 9)
        #expect(PinPolicy.effectiveCap(setting: 9, historyLimit: 10) == 5)
        #expect(PinPolicy.effectiveCap(setting: 5, historyLimit: 7) == 3)
        #expect(PinPolicy.effectiveCap(setting: 5, historyLimit: 1) == 0)
        #expect(PinPolicy.canPin(pinnedCount: 4, setting: 5, historyLimit: 50))
        #expect(!PinPolicy.canPin(pinnedCount: 5, setting: 5, historyLimit: 50))
    }

    @Test func historyLimitBelowPinsIsRefused() {
        #expect(PinPolicy.canSetHistoryLimit(10, pinnedCount: 5, setting: 5))
        #expect(!PinPolicy.canSetHistoryLimit(6, pinnedCount: 5, setting: 5))
        #expect(PinPolicy.minimumHistoryLimit(pinnedCount: 5) == 10)
        #expect(PinPolicy.canSetPinCap(4, pinnedCount: 4))
        #expect(!PinPolicy.canSetPinCap(2, pinnedCount: 4))
    }

    @Test func raisingCapAboveFiveWarns() {
        #expect(PinPolicy.needsWarning(from: 5, to: 6))
        #expect(!PinPolicy.needsWarning(from: 3, to: 5))
        #expect(!PinPolicy.needsWarning(from: 8, to: 7))
    }

    // MARK: Edit

    @Test func editableKinds() {
        #expect(ClipEditing.isEditable(kind: .text, isSensitive: false))
        #expect(ClipEditing.isEditable(kind: .link, isSensitive: false))
        #expect(ClipEditing.isEditable(kind: .color, isSensitive: false))
        #expect(!ClipEditing.isEditable(kind: .richText, isSensitive: false))
        #expect(!ClipEditing.isEditable(kind: .image, isSensitive: false))
        #expect(!ClipEditing.isEditable(kind: .file, isSensitive: false))
        #expect(!ClipEditing.isEditable(kind: .text, isSensitive: true))
    }

    @Test func editInPlaceKeepsIdAndPin() throws {
        let store = try store()
        let first = try add(store, "helo", at: 0)
        try add(store, "b", at: 1)
        try store.pin(id: first, now: base)
        try store.edit(id: first, text: "hello")
        let top = try #require(try store.summaries().first)
        #expect(top.id == first && top.isPinned && top.previewText == "hello")
        #expect(try store.representations(for: first).first?.data == Data("hello".utf8))
        // Copying the edited text again finds the same item.
        #expect(try add(store, "hello", at: 2) == first)
    }

    @Test func editRefusesKindChange() throws {
        let store = try store()
        let link = try store.add(
            clip("https://example.com", kind: .link), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        #expect(throws: ClipEditing.Failure.kindChanged(from: .link, into: .text)) {
            try store.edit(id: link, text: "just words")
        }
        try store.edit(id: link, text: "https://example.org")
        #expect(try store.summaries().first?.previewText == "https://example.org")
        let types = try store.representations(for: link).map(\.type)
        #expect(types == [PasteboardTypes.plainText, PasteboardTypes.url])
        let text = try add(store, "plain", at: 1)
        #expect(throws: ClipEditing.Failure.kindChanged(from: .text, into: .color)) {
            try store.edit(id: text, text: "#ff0000")
        }
    }

    @Test func editNormalisesColourPreview() throws {
        let store = try store()
        let color = try store.add(clip("#fff", kind: .color), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        try store.edit(id: color, text: "#00ff00")
        #expect(try store.summaries().first?.previewText == "#00FF00")
    }

    @Test func editRefusesNonEditable() throws {
        let store = try store()
        let rich = try store.add(clip("x", kind: .richText), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        let secret = try store.add(clip("pw", sensitive: true), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        #expect(throws: ClipEditing.Failure.notEditable) { try store.edit(id: rich, text: "y") }
        #expect(throws: ClipEditing.Failure.notEditable) { try store.edit(id: secret, text: "y") }
        #expect(throws: ClipEditing.Failure.notFound) { try store.edit(id: UUID(), text: "y") }
        let first = try add(store, "a", at: 1)
        #expect(throws: ClipEditing.Failure.empty) { try store.edit(id: first, text: "  \n") }
    }

    @Test func editMergesDuplicateAndKeepsEitherPin() throws {
        let store = try store()
        let first = try add(store, "a", at: 0)
        let second = try add(store, "b", at: 1)
        try store.pin(id: second, now: base)
        try store.edit(id: first, text: "b")
        let items = try store.summaries()
        #expect(items.map(\.id) == [first])
        #expect(items.first?.isPinned == true)
    }

    @Test func editRefusesSensitiveDuplicate() throws {
        let store = try store()
        let secret = try store.add(clip("pw", sensitive: true), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        let first = try add(store, "a", at: 1)
        #expect(throws: ClipEditing.Failure.duplicatesSensitive) { try store.edit(id: first, text: "pw") }
        #expect(try store.summaries().map(\.id).contains(secret))
        #expect(try store.summaries().first { $0.id == first }?.previewText == "a")
    }

    // MARK: Migration

    @Test func migratesExistingV1DatabaseWithoutLoss() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let path = dir.appendingPathComponent("history.sqlite").path
        let key = SymmetricKey(size: .bits256)
        // Build a database as the previous release left it: only the "v1" migration applied.
        do {
            let store = try ItemStore(path: path, key: key)
            try store.add(clip("old"), now: base, limit: 50, sensitiveLifetimeMinutes: 30)
        }
        do {
            let queue = try DatabaseQueue(path: path)
            try queue.write { db in
                try db.execute(sql: "DROP INDEX clip_on_pinnedAt")
                try db.execute(sql: "ALTER TABLE clip DROP COLUMN pinnedAt")
                try db.execute(sql: "DELETE FROM grdb_migrations WHERE identifier = 'v2-pins'")
            }
        }
        let store = try ItemStore(path: path, key: key)
        let items = try store.summaries()
        #expect(items.map(\.previewText) == ["old"])
        #expect(items.first?.isPinned == false)
        try store.pin(id: try #require(items.first?.id), now: base)
        #expect(try store.pinnedCount() == 1)
    }
}
