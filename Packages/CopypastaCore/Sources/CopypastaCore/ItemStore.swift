import CryptoKit
import Foundation
import GRDB

/// Encrypted clipboard history in SQLite (GRDB). Every content column is AES-GCM encrypted;
/// `secure_delete` overwrites deleted rows so removed secrets don't linger in free pages.
public final class ItemStore: Sendable {
    private let dbQueue: DatabaseQueue
    private let cipher: ContentCipher

    /// - Parameter path: the database file, or nil for an in-memory database (tests).
    public init(path: String?, key: SymmetricKey) throws {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA secure_delete = ON")
        }
        if let path {
            dbQueue = try DatabaseQueue(path: path, configuration: config)
        } else {
            dbQueue = try DatabaseQueue(configuration: config)
        }
        cipher = ContentCipher(key: key)
        try Self.migrator.migrate(dbQueue)
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "clip") { table in
                table.column("id", .text).primaryKey()
                table.column("kind", .text).notNull()
                table.column("createdAt", .double).notNull()
                table.column("lastCopiedAt", .double).notNull().indexed()
                table.column("sourceBundleID", .text)
                table.column("isSensitive", .boolean).notNull()
                table.column("expiresAt", .double)
                table.column("fingerprint", .text).notNull().unique()
                table.column("byteSize", .integer).notNull()
                table.column("preview", .blob).notNull()
                table.column("thumbnail", .blob)
                table.column("payload", .blob).notNull()
            }
        }
        // Pins: metadata only, no content column is touched.
        migrator.registerMigration("v2-pins") { db in
            try db.alter(table: "clip") { table in
                table.add(column: "pinnedAt", .double)
            }
            try db.create(index: "clip_on_pinnedAt", on: "clip", columns: ["pinnedAt"])
        }
        return migrator
    }

    /// Pinned items first (most recently pinned first), then the rest, newest first.
    static let order = "pinnedAt IS NULL, pinnedAt DESC, lastCopiedAt DESC"

    /// Stores a copy, or moves an identical existing copy to the front. Prunes to `limit`.
    /// - Returns: the id of the stored (or bumped) item.
    @discardableResult
    public func add(_ clip: CapturedClip, now: Date, limit: Int, sensitiveLifetimeMinutes: Int) throws -> UUID {
        let fingerprint = cipher.fingerprint(clip.dedupeContent)
        let expiresAt =
            clip.isSensitive
            ? SensitiveLifecycle.expiry(from: now, lifetimeMinutes: sensitiveLifetimeMinutes).timeIntervalSince1970
            : nil
        let preview = try cipher.sealString(clip.previewText)
        let thumbnail = try clip.thumbnail.map { try cipher.seal($0) }
        let payload = try cipher.seal(JSONEncoder().encode(clip.representations))

        return try dbQueue.write { db in
            let id: UUID
            if let existingRow = try Row.fetchOne(
                db, sql: "SELECT id, pinnedAt FROM clip WHERE fingerprint = ?", arguments: [fingerprint]),
                let existingID = UUID(uuidString: existingRow["id"])
            {
                let existing: String = existingRow["id"]
                let pinned = (existingRow["pinnedAt"] as Double?) != nil
                // A pinned item stays pinned in its slot; a pinned secret keeps its paused expiry.
                let expiresAt = pinned ? nil : expiresAt
                id = existingID
                try db.execute(
                    sql: """
                        UPDATE clip SET kind = ?, lastCopiedAt = ?, sourceBundleID = ?, isSensitive = ?, expiresAt = ?,
                        byteSize = ?, preview = ?, thumbnail = ?, payload = ? WHERE id = ?
                        """,
                    arguments: [
                        clip.kind.rawValue, now.timeIntervalSince1970, clip.sourceBundleID, clip.isSensitive, expiresAt,
                        clip.byteSize, preview, thumbnail, payload, existing,
                    ]
                )
            } else {
                id = UUID()
                try db.execute(
                    sql: """
                        INSERT INTO clip (id, kind, createdAt, lastCopiedAt, sourceBundleID, isSensitive, expiresAt,
                        fingerprint, byteSize, preview, thumbnail, payload) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                    arguments: [
                        id.uuidString, clip.kind.rawValue, now.timeIntervalSince1970, now.timeIntervalSince1970,
                        clip.sourceBundleID, clip.isSensitive, expiresAt, fingerprint, clip.byteSize, preview,
                        thumbnail, payload,
                    ]
                )
            }
            try Self.prune(db, limit: limit)
            return id
        }
    }

    /// Newest first.
    public func summaries() throws -> [ClipSummary] {
        try dbQueue.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT id, kind, createdAt, lastCopiedAt, sourceBundleID, isSensitive, expiresAt, byteSize,
                    preview, thumbnail, pinnedAt FROM clip ORDER BY \(Self.order)
                    """
            )
            return try rows.compactMap { row in
                guard let id = UUID(uuidString: row["id"]), let kind = ClipKind(rawValue: row["kind"]) else {
                    return nil
                }
                let expires: Double? = row["expiresAt"]
                let thumbnail: Data? = row["thumbnail"]
                let pinnedAt: Double? = row["pinnedAt"]
                return ClipSummary(
                    id: id,
                    kind: kind,
                    createdAt: Date(timeIntervalSince1970: row["createdAt"]),
                    lastCopiedAt: Date(timeIntervalSince1970: row["lastCopiedAt"]),
                    sourceBundleID: row["sourceBundleID"],
                    isSensitive: row["isSensitive"],
                    expiresAt: expires.map { Date(timeIntervalSince1970: $0) },
                    previewText: try cipher.openString(row["preview"]),
                    thumbnail: try thumbnail.map { try cipher.open($0) },
                    byteSize: row["byteSize"],
                    pinnedAt: pinnedAt.map { Date(timeIntervalSince1970: $0) }
                )
            }
        }
    }

    /// The full pasteboard data for one item, decrypted.
    public func representations(for id: UUID) throws -> [Representation] {
        let payload = try dbQueue.read { db in
            try Data.fetchOne(db, sql: "SELECT payload FROM clip WHERE id = ?", arguments: [id.uuidString])
        }
        guard let payload else { return [] }
        return try JSONDecoder().decode([Representation].self, from: cipher.open(payload))
    }

    /// Moves an item to the front (after it was pasted from the picker).
    public func touch(id: UUID, now: Date) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE clip SET lastCopiedAt = ? WHERE id = ?",
                arguments: [now.timeIntervalSince1970, id.uuidString]
            )
        }
    }

    public func delete(id: UUID) throws {
        try dbQueue.write { db in
            try db.execute(sql: "DELETE FROM clip WHERE id = ?", arguments: [id.uuidString])
        }
    }

    /// "Clear history": removes every item that is not pinned. Pins stay.
    public func deleteUnpinned() throws {
        try dbQueue.write { db in
            try db.execute(sql: "DELETE FROM clip WHERE pinnedAt IS NULL")
        }
        try dbQueue.vacuum()
    }

    public func pinnedCount() throws -> Int {
        try dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clip WHERE pinnedAt IS NOT NULL") ?? 0
        }
    }

    /// Pins an item. A pinned sensitive item stops expiring until it is unpinned.
    public func pin(id: UUID, now: Date) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE clip SET pinnedAt = ?, expiresAt = NULL WHERE id = ? AND pinnedAt IS NULL",
                arguments: [now.timeIntervalSince1970, id.uuidString]
            )
        }
    }

    /// Unpins an item. A sensitive item's countdown restarts from `now` with the full lifetime.
    public func unpin(id: UUID, now: Date, sensitiveLifetimeMinutes: Int) throws {
        let expiry = SensitiveLifecycle.expiry(from: now, lifetimeMinutes: sensitiveLifetimeMinutes)
        try dbQueue.write { db in
            try db.execute(
                sql: """
                    UPDATE clip SET pinnedAt = NULL,
                    expiresAt = CASE WHEN isSensitive THEN ? ELSE NULL END WHERE id = ?
                    """,
                arguments: [expiry.timeIntervalSince1970, id.uuidString]
            )
        }
    }

    /// Replaces the content of a text, link or colour item, keeping its id, pin and slot.
    /// When the new text equals another stored item, that item is removed (the result is pinned if
    /// either was), unless it is sensitive: then nothing changes and the edit fails.
    public func edit(id: UUID, text: String) throws(ClipEditing.Failure) {
        do {
            try dbQueue.write { db in
                guard
                    let row = try Row.fetchOne(
                        db, sql: "SELECT kind, isSensitive, sourceBundleID, pinnedAt FROM clip WHERE id = ?",
                        arguments: [id.uuidString]),
                    let kind = ClipKind(rawValue: row["kind"])
                else { throw ClipEditing.Failure.notFound }
                guard ClipEditing.isEditable(kind: kind, isSensitive: row["isSensitive"]) else {
                    throw ClipEditing.Failure.notEditable
                }
                let clip = try ClipEditing.clip(text: text, kind: kind, sourceBundleID: row["sourceBundleID"]).get()
                let fingerprint = cipher.fingerprint(clip.dedupeContent)
                var pinnedAt: Double? = row["pinnedAt"]
                if let other = try Row.fetchOne(
                    db, sql: "SELECT id, isSensitive, pinnedAt FROM clip WHERE fingerprint = ? AND id != ?",
                    arguments: [fingerprint, id.uuidString])
                {
                    if other["isSensitive"] as Bool { throw ClipEditing.Failure.duplicatesSensitive }
                    if pinnedAt == nil { pinnedAt = other["pinnedAt"] }
                    try db.execute(sql: "DELETE FROM clip WHERE id = ?", arguments: [other["id"] as String])
                }
                try db.execute(
                    sql: """
                        UPDATE clip SET fingerprint = ?, byteSize = ?, preview = ?, thumbnail = NULL, payload = ?,
                        pinnedAt = ? WHERE id = ?
                        """,
                    arguments: [
                        fingerprint, clip.byteSize, try cipher.sealString(clip.previewText),
                        try cipher.seal(JSONEncoder().encode(clip.representations)), pinnedAt, id.uuidString,
                    ]
                )
            }
        } catch let failure as ClipEditing.Failure {
            throw failure
        } catch {
            throw .storage(String(describing: error))
        }
    }

    /// Deletes sensitive items whose lifetime ended. Returns their ids.
    @discardableResult
    public func deleteExpired(now: Date) throws -> [UUID] {
        try dbQueue.write { db in
            let ids = try String.fetchAll(
                db,
                sql: "SELECT id FROM clip WHERE expiresAt IS NOT NULL AND expiresAt <= ?",
                arguments: [now.timeIntervalSince1970]
            )
            try db.execute(
                sql: "DELETE FROM clip WHERE expiresAt IS NOT NULL AND expiresAt <= ?",
                arguments: [now.timeIntervalSince1970]
            )
            return ids.compactMap(UUID.init(uuidString:))
        }
    }

    /// Keeps the pins and only the newest unpinned items, `limit` items in all. Pins are never pruned.
    public func prune(limit: Int) throws {
        try dbQueue.write { db in try Self.prune(db, limit: limit) }
    }

    public func count() throws -> Int {
        try dbQueue.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clip") ?? 0 }
    }

    private static func prune(_ db: Database, limit: Int) throws {
        try db.execute(
            sql: """
                DELETE FROM clip WHERE pinnedAt IS NULL AND id NOT IN (
                SELECT id FROM clip WHERE pinnedAt IS NULL ORDER BY lastCopiedAt DESC
                LIMIT max(0, ? - (SELECT COUNT(*) FROM clip WHERE pinnedAt IS NOT NULL)))
                """,
            arguments: [HistoryLimit.clamp(limit)]
        )
    }
}
