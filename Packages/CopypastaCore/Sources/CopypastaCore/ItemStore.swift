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
        return migrator
    }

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
            if let existing = try String.fetchOne(
                db, sql: "SELECT id FROM clip WHERE fingerprint = ?", arguments: [fingerprint]),
                let existingID = UUID(uuidString: existing)
            {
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
                    preview, thumbnail FROM clip ORDER BY lastCopiedAt DESC
                    """
            )
            return try rows.compactMap { row in
                guard let id = UUID(uuidString: row["id"]), let kind = ClipKind(rawValue: row["kind"]) else {
                    return nil
                }
                let expires: Double? = row["expiresAt"]
                let thumbnail: Data? = row["thumbnail"]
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
                    byteSize: row["byteSize"]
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

    public func deleteAll() throws {
        try dbQueue.write { db in
            try db.execute(sql: "DELETE FROM clip")
        }
        try dbQueue.vacuum()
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

    /// Keeps only the newest `limit` items.
    public func prune(limit: Int) throws {
        try dbQueue.write { db in try Self.prune(db, limit: limit) }
    }

    public func count() throws -> Int {
        try dbQueue.read { db in try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM clip") ?? 0 }
    }

    private static func prune(_ db: Database, limit: Int) throws {
        try db.execute(
            sql: "DELETE FROM clip WHERE id NOT IN (SELECT id FROM clip ORDER BY lastCopiedAt DESC LIMIT ?)",
            arguments: [HistoryLimit.clamp(limit)]
        )
    }
}
