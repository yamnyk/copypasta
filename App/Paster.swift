import AppKit
import Carbon.HIToolbox
import CopypastaCore

/// Puts content on the general pasteboard and, when allowed, sends ⌘V to the frontmost app.
@MainActor
enum Paster {
    enum Outcome: Equatable {
        case pasted
        case copiedOnly(Reason)
    }

    enum Reason: Equatable {
        case noAccessibility
        case secureInput
    }

    /// Whether macOS lets copypasta post keyboard events.
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Registers copypasta in the Accessibility list (and may show the system prompt).
    static func requestAccess() {
        // Literal value of kAXTrustedCheckOptionPrompt; the global is not concurrency-safe in Swift 6.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// Writes the stored representations back, one pasteboard item per original item, plus
    /// copypasta's marker so the monitor ignores this write. Returns the new change count.
    @discardableResult
    static func write(_ representations: [Representation]) -> Int {
        let grouped = Dictionary(grouping: representations, by: \.itemIndex)
        let items: [NSPasteboardItem] = grouped.keys.sorted().map { index in
            let item = NSPasteboardItem()
            for rep in grouped[index] ?? [] {
                item.setData(rep.data, forType: NSPasteboard.PasteboardType(rep.type))
            }
            return item
        }
        return write(items: items)
    }

    /// Writes plain text only.
    @discardableResult
    static func write(plainText: String) -> Int {
        let item = NSPasteboardItem()
        item.setString(plainText, forType: .string)
        return write(items: [item])
    }

    private static func write(items: [NSPasteboardItem]) -> Int {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let marked = items.isEmpty ? [NSPasteboardItem()] : items
        marked[0].setData(Data(), forType: NSPasteboard.PasteboardType(AppIdentity.ownPasteboardMarker))
        pasteboard.writeObjects(marked)
        return pasteboard.changeCount
    }

    /// Sends ⌘V if allowed. Call after the panel is hidden.
    static func pasteIntoFrontApp() -> Outcome {
        guard isTrusted else { return .copiedOnly(.noAccessibility) }
        if IsSecureEventInputEnabled() { return .copiedOnly(.secureInput) }
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyV = CGKeyCode(kVK_ANSI_V)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cgAnnotatedSessionEventTap)
        keyUp?.post(tap: .cgAnnotatedSessionEventTap)
        return .pasted
    }
}
