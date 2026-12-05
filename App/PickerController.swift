import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Shows and hides the picker strip. Step 1 spike: one hard-coded item.
@MainActor
final class PickerController {
    private var panel: PickerPanel?
    private let spikeText = "copypasta spike ✓ — pasted at "
    private let model = SpikeModel()

    func toggle() {
        if let panel, panel.isVisible {
            hide()
        } else {
            show()
        }
    }

    private func show() {
        let screen = screenUnderCursor()
        let frame = screen.visibleFrame
        let height: CGFloat = 290
        let rect = NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: height)

        let panel = self.panel ?? makePanel(rect: rect)
        panel.setFrame(rect, display: true)
        model.status = Paster.isTrusted ? "Return pastes · Esc closes" : "No Accessibility access: Return copies only"
        // Become key without activating the app: the previous app stays frontmost.
        panel.makeKeyAndOrderFront(nil)
        self.panel = panel
    }

    private func hide() {
        panel?.orderOut(nil)
    }

    private func makePanel(rect: NSRect) -> PickerPanel {
        let panel = PickerPanel(contentRect: rect)
        panel.contentView = NSHostingView(rootView: SpikeStripView(model: model))
        panel.onKeyDown = { [weak self] event in self?.handle(event) ?? false }
        return panel
    }

    private func handle(_ event: NSEvent) -> Bool {
        switch Int(event.keyCode) {
        case kVK_Escape:
            hide()
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            paste()
            return true
        default:
            return false
        }
    }

    private func paste() {
        let text = spikeText + Date().formatted(date: .omitted, time: .standard)
        hide()
        // Let the window server finish hiding the panel before posting ⌘V.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            switch Paster.paste(text: text) {
            case .pasted:
                break
            case .copiedOnly(let reason):
                // Access is requested only at launch (onboarding window); here the item is just copied.
                NSLog("copypasta: copied only (%@)", reason)
            }
        }
    }

    private func screenUnderCursor() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}

@MainActor
@Observable
final class SpikeModel {
    var status = ""
}

private struct SpikeStripView: View {
    let model: SpikeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.status).font(.caption).foregroundStyle(.secondary)
            RoundedRectangle(cornerRadius: 14)
                .fill(.background)
                .overlay(alignment: .topLeading) {
                    Text("copypasta spike ✓").padding(12)
                }
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.accentColor, lineWidth: 3))
                .frame(width: 220, height: 220)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
    }
}
