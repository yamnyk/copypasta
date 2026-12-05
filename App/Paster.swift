import AppKit
import Carbon.HIToolbox
import CopypastaCore

/// Puts content on the general pasteboard and, when allowed, sends ⌘V to the frontmost app.
@MainActor
enum Paster {
    enum Outcome: Equatable {
        case pasted
        case copiedOnly(reason: String)
    }

    /// Whether macOS lets copypasta post keyboard events.
    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows the system Accessibility prompt (once per app identity).
    static func requestAccess() {
        // Literal value of kAXTrustedCheckOptionPrompt; the global is not concurrency-safe in Swift 6.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// Writes `text` and pastes it. The caller must already have hidden the panel.
    static func paste(text: String) -> Outcome {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setData(Data(), forType: NSPasteboard.PasteboardType(AppIdentity.ownPasteboardMarker))
        pasteboard.writeObjects([item])

        guard isTrusted else {
            return .copiedOnly(reason: "Accessibility access not granted")
        }
        if IsSecureEventInputEnabled() {
            return .copiedOnly(reason: "Secure Input is on in another app")
        }
        postCommandV()
        return .pasted
    }

    private static func postCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyV = CGKeyCode(kVK_ANSI_V)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cgAnnotatedSessionEventTap)
        keyUp?.post(tap: .cgAnnotatedSessionEventTap)
    }
}
