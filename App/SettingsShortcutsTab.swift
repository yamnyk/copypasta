import AppKit
import KeyboardShortcuts
import SwiftUI

// MARK: Shortcuts

struct ShortcutsTab: View {
    let settings: AppSettings
    /// Bumped by "Reset all" so every recorder re-reads its stored shortcut.
    @State private var generation = 0
    @State private var digitMessage: String?

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Open history:", name: .togglePicker)
                    .shortcutValidation { shortcut in
                        Self.result(bindings.conflict(openHotkey: KeyCombo(shortcut)))
                    }
                Text("Avoid shortcuts that use only ⌥ and ⇧: macOS blocks them in password fields.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("In the picker") {
                shortcutRow("← → or ↑ ↓", "Move between cards")
                shortcutRow("↩", "Paste")
                shortcutRow("Esc", "Leave search, then close")
                ForEach(PickerBindings.Action.allCases, id: \.self) { action in
                    KeyboardShortcuts.Recorder(action.title, name: action.name)
                        .shortcutValidation { shortcut in
                            Self.result(bindings.conflict(recording: KeyCombo(shortcut), for: action))
                        }
                }
                digitModifiersRow
                Text(
                    "Only combinations with ⌘, ⌥ or ⌃ can be recorded. Moving between cards (arrows), paste (↩) and Esc are fixed."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Section {
                Button("Reset All Shortcuts") {
                    PickerBindings.resetAll(settings: settings)
                    digitMessage = nil
                    generation += 1
                }
            }
        }
        .formStyle(.grouped)
        .id(generation)
    }

    private var bindings: PickerBindings {
        PickerBindings.current(digitModifiers: settings.cardDigitModifiers)
    }

    private static func result(_ owner: PickerBindings.Owner?) -> KeyboardShortcuts.ValidationResult {
        guard let owner else { return .allow }
        return .disallow(reason: String(localized: "Already used by “\(owner.title)”."))
    }

    /// ⌃ ⌥ ⇧ ⌘ toggles for "select card 1–9"; the digits themselves are fixed.
    private var digitModifiersRow: some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 10) {
                    ForEach(Self.digitModifierChoices, id: \.glyph) { choice in
                        Toggle(isOn: digitBinding(choice.flag)) {
                            Text(verbatim: choice.glyph).font(.system(.body, design: .monospaced))
                        }
                        .toggleStyle(.button)
                    }
                    Text(verbatim: "1–9").font(.system(.body, design: .monospaced))
                }
                if let digitMessage {
                    Text(digitMessage).font(.caption).foregroundStyle(.red)
                }
            }
        } label: {
            Text("Select card 1–9")
        }
    }

    private static let digitModifierChoices: [(glyph: String, flag: NSEvent.ModifierFlags)] = [
        ("⌃", .control), ("⌥", .option), ("⇧", .shift), ("⌘", .command),
    ]

    private func digitBinding(_ flag: NSEvent.ModifierFlags) -> Binding<Bool> {
        Binding {
            settings.cardDigitModifiers.contains(flag)
        } set: { isOn in
            var modifiers = settings.cardDigitModifiers
            if isOn { modifiers.insert(flag) } else { modifiers.remove(flag) }
            guard let valid = PickerBindings.validDigitModifiers(modifiers) else {
                digitMessage = String(localized: "Keep at least one of ⌃, ⌥ or ⌘.")
                return
            }
            if let owner = bindings.conflict(digitModifiers: valid) {
                digitMessage = String(localized: "Already used by “\(owner.title)”.")
                return
            }
            digitMessage = nil
            settings.cardDigitModifiers = valid
        }
    }

    private func shortcutRow(_ keys: String, _ action: LocalizedStringKey) -> some View {
        LabeledContent {
            Text(verbatim: keys).font(.system(.body, design: .monospaced))
        } label: {
            Text(action)
        }
    }
}
