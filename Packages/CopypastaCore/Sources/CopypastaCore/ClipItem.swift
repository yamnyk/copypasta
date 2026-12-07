import Foundation

/// One pasteboard representation of one pasteboard item.
public struct Representation: Codable, Sendable, Equatable {
    public var itemIndex: Int
    public var type: String
    public var data: Data

    public init(itemIndex: Int, type: String, data: Data) {
        self.itemIndex = itemIndex
        self.type = type
        self.data = data
    }
}

/// A copy read from the pasteboard, ready to store.
public struct CapturedClip: Sendable {
    public var kind: ClipKind
    public var representations: [Representation]
    /// Text shown on the card and used by search (file paths for files, hex for colours).
    public var previewText: String
    /// Small PNG for image cards.
    public var thumbnail: Data?
    /// What de-duplication compares: the plain text when there is one, otherwise the main data.
    public var dedupeContent: Data
    public var sourceBundleID: String?
    public var isSensitive: Bool

    public init(
        kind: ClipKind,
        representations: [Representation],
        previewText: String,
        thumbnail: Data?,
        dedupeContent: Data,
        sourceBundleID: String?,
        isSensitive: Bool
    ) {
        self.kind = kind
        self.representations = representations
        self.previewText = previewText
        self.thumbnail = thumbnail
        self.dedupeContent = dedupeContent
        self.sourceBundleID = sourceBundleID
        self.isSensitive = isSensitive
    }

    public var byteSize: Int { representations.reduce(0) { $0 + $1.data.count } }
}

/// What the picker shows for a stored item. Full content stays encrypted until it is pasted.
public struct ClipSummary: Identifiable, Sendable, Equatable {
    public var id: UUID
    public var kind: ClipKind
    public var createdAt: Date
    public var lastCopiedAt: Date
    public var sourceBundleID: String?
    public var isSensitive: Bool
    public var expiresAt: Date?
    public var previewText: String
    public var thumbnail: Data?
    public var byteSize: Int
    /// When the item was pinned; nil when it is not pinned. Pinned items come first.
    public var pinnedAt: Date?

    public var isPinned: Bool { pinnedAt != nil }

    /// Text, links and colours can be edited; formatted text, images, files and sensitive items can't.
    public var isEditable: Bool { ClipEditing.isEditable(kind: kind, isSensitive: isSensitive) }

    public init(
        id: UUID,
        kind: ClipKind,
        createdAt: Date,
        lastCopiedAt: Date,
        sourceBundleID: String?,
        isSensitive: Bool,
        expiresAt: Date?,
        previewText: String,
        thumbnail: Data?,
        byteSize: Int,
        pinnedAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt
        self.sourceBundleID = sourceBundleID
        self.isSensitive = isSensitive
        self.expiresAt = expiresAt
        self.previewText = previewText
        self.thumbnail = thumbnail
        self.byteSize = byteSize
        self.pinnedAt = pinnedAt
    }
}
