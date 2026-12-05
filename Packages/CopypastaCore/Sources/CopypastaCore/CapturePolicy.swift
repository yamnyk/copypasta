/// Decides whether a copy is stored, and whether it counts as sensitive.
public struct CapturePolicy: Sendable, Equatable {
    public enum Decision: Equatable, Sendable {
        case skip(SkipReason)
        case store(isSensitive: Bool)
    }

    public enum SkipReason: Equatable, Sendable {
        case ownWrite
        case paused
        case transient
        case tooLarge
        case empty
    }

    public var maxItemBytes: Int
    public var skipTransient: Bool
    public var isPaused: Bool

    public init(maxItemBytes: Int, skipTransient: Bool, isPaused: Bool) {
        self.maxItemBytes = maxItemBytes
        self.skipTransient = skipTransient
        self.isPaused = isPaused
    }

    /// - Parameters:
    ///   - types: every pasteboard type on the copy (all items).
    ///   - byteSize: total bytes of the data copypasta would store.
    ///   - isFileReference: file copies are tiny references, so the size cap never applies.
    public func decide(types: Set<String>, byteSize: Int, isFileReference: Bool) -> Decision {
        if types.contains(AppIdentity.ownPasteboardMarker) { return .skip(.ownWrite) }
        if isPaused { return .skip(.paused) }
        if types.isEmpty || byteSize == 0 { return .skip(.empty) }
        let transient =
            types.contains(PasteboardTypes.transient) || !types.isDisjoint(with: PasteboardTypes.legacyTransient)
        if transient && skipTransient { return .skip(.transient) }
        if !isFileReference && byteSize > maxItemBytes { return .skip(.tooLarge) }
        let concealed =
            types.contains(PasteboardTypes.concealed) || !types.isDisjoint(with: PasteboardTypes.legacyConcealed)
        return .store(isSensitive: concealed || transient)
    }
}
