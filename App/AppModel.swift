import AppKit
import CopypastaCore
import Observation

/// Owns the history: watches the clipboard, stores copies, pastes, deletes and expires items.
@MainActor
@Observable
final class AppModel {
    let settings: AppSettings
    private(set) var items: [ClipSummary] = []
    private(set) var isReady = false

    private var store: ItemStore?
    private let keyProvider: KeyProvider = KeychainKeyProvider()
    private var lastChangeCount = NSPasteboard.general.changeCount
    private var monitorTimer: Timer?
    private var expiryTimer: Timer?

    /// The history item the system clipboard holds right now, and the change count when that was
    /// recorded. Used to clear the clipboard when a sensitive item goes away.
    private var clipboardItemID: UUID?
    private var clipboardChangeCount: Int?

    var onToast: ((String) -> Void)?

    init(settings: AppSettings) {
        self.settings = settings
    }

    // MARK: Startup

    func start() {
        openStore()
        monitorTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPasteboard() }
        }
        expiryTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.expireSensitiveItems() }
        }
    }

    /// True once copypasta has created its history on this Mac (any earlier launch).
    static var databaseExists: Bool { FileManager.default.fileExists(atPath: databaseURL.path) }

    private static var databaseURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent(AppIdentity.name, isDirectory: true).appendingPathComponent("history.sqlite")
    }

    private func openStore() {
        do {
            let key = try keyProvider.loadOrCreateKey()
            try FileManager.default.createDirectory(
                at: Self.databaseURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let store = try ItemStore(path: Self.databaseURL.path, key: key)
            items = try store.summaries()
            self.store = store
            isReady = true
        } catch KeyError.accessDenied {
            recoverFromUnreadableHistory(
                message: String(localized: "copypasta can't read its encryption key in the Keychain."),
                detail: String(
                    localized:
                        "This happens if you clicked Deny when macOS asked for access after an update. Try again and click Always Allow, or start a new, empty history."
                )
            )
        } catch {
            recoverFromUnreadableHistory(
                message: String(localized: "copypasta can't open its history."),
                detail: String(
                    localized:
                        "The history can't be decrypted or the database is damaged. You can try again or start a new, empty history."
                )
            )
        }
    }

    private func recoverFromUnreadableHistory(message: String, detail: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = detail
        alert.addButton(withTitle: String(localized: "Try Again"))
        alert.addButton(withTitle: String(localized: "Start New History…"))
        alert.addButton(withTitle: String(localized: "Quit"))
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            openStore()
        case .alertSecondButtonReturn:
            if confirm(
                String(localized: "Start a new, empty history?"),
                detail: String(localized: "Everything in the old history is deleted for good. This can't be undone."),
                action: String(localized: "Delete and Start Over")
            ) {
                resetHistory()
            } else {
                openStore()
            }
        default:
            NSApp.terminate(nil)
        }
    }

    private func resetHistory() {
        try? keyProvider.resetKey()
        let directory = Self.databaseURL.deletingLastPathComponent()
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent("history.sqlite" + suffix))
        }
        openStore()
    }

    // MARK: Capture

    private func checkPasteboard() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        if let until = settings.pausedUntil, until <= Date() { settings.pausedUntil = nil }

        let result = PasteboardReader.read(
            pasteboard,
            frontmostBundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        )
        if result.types.contains(AppIdentity.ownPasteboardMarker) { return }

        clipboardItemID = nil
        clipboardChangeCount = nil
        guard let store, var clip = result.clip else { return }
        let policy = CapturePolicy(
            maxItemBytes: settings.maxItemBytes,
            skipTransient: settings.skipTransient,
            isPaused: settings.isPaused
        )
        guard
            case .store(let isSensitive) = policy.decide(
                types: result.types,
                byteSize: clip.byteSize,
                isFileReference: result.isFileReference
            )
        else { return }
        clip.isSensitive = isSensitive
        do {
            let id = try store.add(
                clip,
                now: Date(),
                limit: settings.historyLimit,
                sensitiveLifetimeMinutes: settings.sensitiveLifetimeMinutes
            )
            clipboardItemID = id
            clipboardChangeCount = pasteboard.changeCount
            reload()
        } catch {
            NSLog("copypasta: storing a copy failed: %@", error.localizedDescription)
        }
    }

    func reload() {
        guard let store else { return }
        items = (try? store.summaries()) ?? items
    }

    // MARK: Actions

    /// Writes an item to the clipboard and pastes it into the frontmost app.
    func paste(_ item: ClipSummary, plainText: Bool) {
        guard let store else { return }
        let representations = (try? store.representations(for: item.id)) ?? []
        let changeCount: Int
        if plainText {
            let text =
                representations.first { $0.type == PasteboardTypes.plainText }
                .flatMap { String(bytes: $0.data, encoding: .utf8) } ?? item.previewText
            changeCount = Paster.write(plainText: text)
        } else {
            changeCount = Paster.write(representations)
        }
        lastChangeCount = changeCount
        clipboardItemID = item.id
        clipboardChangeCount = changeCount

        switch Paster.pasteIntoFrontApp() {
        case .pasted:
            break
        case .copiedOnly(.noAccessibility):
            onToast?(String(localized: "Copied — press ⌘V"))
        case .copiedOnly(.secureInput):
            onToast?(String(localized: "Copied — another app has Secure Input on, press ⌘V"))
        }

        if item.isSensitive && !item.isPinned {
            // Give the target app a moment to read the clipboard, then delete the secret everywhere.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.delete(item)
            }
        } else {
            try? store.touch(id: item.id, now: Date())
            reload()
        }
    }

    func delete(_ item: ClipSummary) {
        guard let store else { return }
        try? store.delete(id: item.id)
        clearClipboardIfHolding(item.id)
        reload()
    }

    func clearHistory() {
        guard let store else { return }
        if let id = clipboardItemID, let held = items.first(where: { $0.id == id }), held.isSensitive, !held.isPinned {
            clearClipboardIfHolding(id)
        }
        try? store.deleteUnpinned()
        reload()
    }

    /// Asks first, then clears everything but the pinned items.
    func confirmAndClearHistory() {
        NSApp.activate(ignoringOtherApps: true)
        if confirm(
            String(localized: "Clear the whole history?"),
            detail: String(localized: "All saved copies except pinned ones are deleted. This can't be undone."),
            action: String(localized: "Clear History")
        ) {
            clearHistory()
        }
    }

    func applyHistoryLimit() {
        try? store?.prune(limit: settings.historyLimit)
        reload()
    }

    func pause(minutes: Int?) {
        settings.pausedUntil = minutes.map { Date().addingTimeInterval(TimeInterval($0) * 60) } ?? .distantFuture
    }

    func resume() {
        settings.pausedUntil = nil
    }

    // MARK: Sensitive items

    private func expireSensitiveItems() {
        guard let store, items.contains(where: { $0.expiresAt != nil }) else { return }
        guard let expired = try? store.deleteExpired(now: Date()), !expired.isEmpty else { return }
        for id in expired { clearClipboardIfHolding(id) }
        reload()
    }

    private func clearClipboardIfHolding(_ id: UUID) {
        let pasteboard = NSPasteboard.general
        guard
            SensitiveLifecycle.shouldClearClipboard(
                deletedItemID: id,
                clipboardItemID: clipboardItemID,
                currentChangeCount: pasteboard.changeCount,
                recordedChangeCount: clipboardChangeCount
            )
        else { return }
        guard items.first(where: { $0.id == id })?.isSensitive ?? true else { return }
        pasteboard.clearContents()
        lastChangeCount = pasteboard.changeCount
        clipboardItemID = nil
        clipboardChangeCount = nil
    }

    // MARK: Helpers

    private func confirm(_ message: String, detail: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = detail
        alert.addButton(withTitle: action).hasDestructiveAction = true
        alert.addButton(withTitle: String(localized: "Cancel"))
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Full plain or rich content for a rich text card, decrypted off the main thread.
    nonisolated func richPreview(for id: UUID, store: ItemStore) async -> AttributedString? {
        guard let reps = try? store.representations(for: id),
            let rtf = reps.first(where: { $0.type == PasteboardTypes.rtf })?.data,
            let attributed = NSAttributedString(rtf: rtf, documentAttributes: nil)
        else { return nil }
        let clipped = attributed.attributedSubstring(from: NSRange(location: 0, length: min(attributed.length, 1500)))
        return try? AttributedString(clipped, including: \.appKit)
    }

    var storeForPreviews: ItemStore? { store }
}

// MARK: Pins and editing

extension AppModel {
    /// Pins or unpins an item. Pinning past the cap is refused with a toast.
    func togglePin(_ item: ClipSummary) {
        guard let store else { return }
        let now = Date()
        if item.isPinned {
            try? store.unpin(id: item.id, now: now, sensitiveLifetimeMinutes: settings.sensitiveLifetimeMinutes)
        } else {
            let pinned = items.filter(\.isPinned).count
            guard PinPolicy.canPin(pinnedCount: pinned, setting: settings.pinCap, historyLimit: settings.historyLimit)
            else {
                onToast?(Self.pinLimitMessage(cap: settings.effectivePinCap))
                return
            }
            try? store.pin(id: item.id, now: now)
        }
        reload()
    }

    static func pinLimitMessage(cap: Int) -> String {
        cap == 0
            ? String(localized: "Pinning needs a history size of 2 or more. Change it in Settings.")
            : String(localized: "Pinned limit reached (\(cap)). Unpin one or raise the limit in Settings.")
    }

    var pinnedCount: Int { items.filter(\.isPinned).count }

    /// The text an edit starts from: the stored plain text, or the card text.
    func plainText(of item: ClipSummary) -> String {
        let representations = (try? store?.representations(for: item.id)) ?? []
        return representations.first { $0.type == PasteboardTypes.plainText }
            .flatMap { String(bytes: $0.data, encoding: .utf8) } ?? item.previewText
    }

    /// Saves an edit of a text, link or colour item in place.
    func edit(_ item: ClipSummary, text: String) throws(ClipEditing.Failure) {
        guard let store else { throw .notFound }
        try store.edit(id: item.id, text: text)
        reload()
    }
}
