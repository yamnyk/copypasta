import AppKit
import KeyboardShortcuts
import SwiftUI

/// The picker hotkey as keycaps, e.g. ⌃ ⌘ V. Follows the shortcut set in Settings.
struct HotkeyCaps: View {
    var body: some View {
        let parts = Self.parts(of: KeyboardShortcuts.getShortcut(for: .togglePicker))
        HStack(spacing: 6) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                KeycapView(label: part)
            }
        }
    }

    /// Splits a shortcut into modifier glyphs and the key.
    static func parts(of shortcut: KeyboardShortcuts.Shortcut?) -> [String] {
        guard let shortcut else { return [] }
        let text = shortcut.description
        let modifiers = text.prefix { keycapModifierGlyphs.contains($0) }.map(String.init)
        let key = String(text.dropFirst(modifiers.count))
        return key.isEmpty ? modifiers : modifiers + [key]
    }
}

private let keycapModifierGlyphs: Set<Character> = ["⌃", "⌥", "⇧", "⌘", "🌐"]

/// Modifier glyphs in macOS order (⌃ ⌥ ⇧ ⌘), one keycap each.
private func modifierCaps(_ modifiers: NSEvent.ModifierFlags) -> [String] {
    var caps: [String] = []
    if modifiers.contains(.control) { caps.append("⌃") }
    if modifiers.contains(.option) { caps.append("⌥") }
    if modifiers.contains(.shift) { caps.append("⇧") }
    if modifiers.contains(.command) { caps.append("⌘") }
    return caps
}

/// Key hints along the bottom of the strip.
struct HintBar: View {
    let bindings: PickerBindings
    @Environment(\.pickerStyle) private var style

    var body: some View {
        HStack(spacing: 22) {
            hint(["←", "→"], Text("move"))
            hint(["↩"], Text("paste"))
            hint(caps(.pastePlain), Text("plain text"))
            hint(modifierCaps(bindings.digitModifiers) + ["1–9"], Text("jump to card"))
            hint(caps(.delete), Text("delete"))
            hint(caps(.pin), Text("pin"))
            hint(caps(.edit), Text("edit"))
            hint(caps(.compactOn), Text("compact"))
            hint(caps(.lock), Text("lock"))
            hint(["esc"], Text("close"))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, style == .sticker ? 20 : 16)
        .frame(height: style == .sticker ? StickerMetrics.hintBar : SystemMetrics.hintBar)
    }

    /// Keycaps for an action's current shortcut; empty when the user cleared it (hint hidden).
    private func caps(_ action: PickerBindings.Action) -> [String] {
        HotkeyCaps.parts(of: bindings.shortcuts[action]?.shortcut)
    }

    @ViewBuilder private func hint(_ keys: [String], _ label: Text) -> some View {
        if !keys.isEmpty { hintContent(keys, label) }
    }

    private func hintContent(_ keys: [String], _ label: Text) -> some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { KeycapView(label: $0) }
            if style == .sticker {
                label
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Sticker.paper)
                    .padding(.leading, 2)
            } else {
                label.font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
