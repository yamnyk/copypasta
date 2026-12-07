import AppKit
import Carbon.HIToolbox
import KeyboardShortcuts

/// In-picker shortcuts the user can change in Settings > Shortcuts. They use KeyboardShortcuts'
/// storage and defaults, but no handler is ever attached, so they are never registered as global
/// hotkeys: the picker matches them itself while it is open.
extension KeyboardShortcuts.Name {
    static let pickerPastePlain = Self("pickerPastePlain", default: .init(.return, modifiers: [.shift]))
    static let pickerLock = Self("pickerLock", default: .init(.l, modifiers: [.command]))
    static let pickerCompactOn = Self("pickerCompactOn", default: .init(.minus, modifiers: [.command]))
    static let pickerCompactOff = Self("pickerCompactOff", default: .init(.equal, modifiers: [.command]))
    static let pickerDelete = Self("pickerDelete", default: .init(.delete, modifiers: [.command]))
    static let pickerPin = Self("pickerPin", default: .init(.p, modifiers: [.command]))
    static let pickerEdit = Self("pickerEdit", default: .init(.e, modifiers: [.command]))
}

/// A key code plus the modifiers that matter for matching (⌃ ⌥ ⇧ ⌘).
struct KeyCombo: Hashable {
    static let relevantModifiers: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

    let keyCode: Int
    let modifiers: NSEvent.ModifierFlags

    init(keyCode: Int, modifiers: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(Self.relevantModifiers)
    }

    init(_ shortcut: KeyboardShortcuts.Shortcut) {
        self.init(keyCode: shortcut.carbonKeyCode, modifiers: shortcut.modifiers)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.keyCode == rhs.keyCode && lhs.modifiers.rawValue == rhs.modifiers.rawValue
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(keyCode)
        hasher.combine(modifiers.rawValue)
    }

    var shortcut: KeyboardShortcuts.Shortcut {
        KeyboardShortcuts.Shortcut(KeyboardShortcuts.Key(rawValue: keyCode), modifiers: modifiers)
    }
}

/// A snapshot of every configurable picker shortcut, and the rules for matching and conflicts.
struct PickerBindings: Equatable {
    enum Action: CaseIterable, Hashable {
        case pastePlain, lock, compactOn, compactOff, delete, pin, edit

        var name: KeyboardShortcuts.Name {
            switch self {
            case .pastePlain: .pickerPastePlain
            case .lock: .pickerLock
            case .compactOn: .pickerCompactOn
            case .compactOff: .pickerCompactOff
            case .delete: .pickerDelete
            case .pin: .pickerPin
            case .edit: .pickerEdit
            }
        }

        /// Shown in Settings and in conflict messages.
        var title: String {
            switch self {
            case .pastePlain: String(localized: "Paste as plain text")
            case .lock: String(localized: "Lock the picker open")
            case .compactOn: String(localized: "Compact mode on")
            case .compactOff: String(localized: "Compact mode off")
            case .delete: String(localized: "Delete the selected card")
            case .pin: String(localized: "Pin or unpin the selected card")
            case .edit: String(localized: "Edit the selected card")
            }
        }
    }

    /// Who already uses a key: a picker action, the card digits or the global open hotkey.
    enum Owner: Equatable {
        case action(Action)
        case digits
        case openHotkey

        var title: String {
            switch self {
            case .action(let action): action.title
            case .digits: String(localized: "Select card 1–9")
            case .openHotkey: String(localized: "Open history")
            }
        }
    }

    static let defaultDigitModifiers: NSEvent.ModifierFlags = .command
    static let digitKeyCodes = [
        kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
    ]

    /// nil (unset) shortcuts are allowed: the user cleared that action.
    var shortcuts: [Action: KeyCombo]
    var digitModifiers: NSEvent.ModifierFlags
    /// The global open hotkey, only for conflict checks.
    var openHotkey: KeyCombo?

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.shortcuts == rhs.shortcuts && lhs.digitModifiers.rawValue == rhs.digitModifiers.rawValue
            && lhs.openHotkey == rhs.openHotkey
    }

    static let defaults = PickerBindings(
        shortcuts: [
            .pastePlain: KeyCombo(keyCode: kVK_Return, modifiers: .shift),
            .lock: KeyCombo(keyCode: kVK_ANSI_L, modifiers: .command),
            .compactOn: KeyCombo(keyCode: kVK_ANSI_Minus, modifiers: .command),
            .compactOff: KeyCombo(keyCode: kVK_ANSI_Equal, modifiers: .command),
            .delete: KeyCombo(keyCode: kVK_Delete, modifiers: .command),
            .pin: KeyCombo(keyCode: kVK_ANSI_P, modifiers: .command),
            .edit: KeyCombo(keyCode: kVK_ANSI_E, modifiers: .command),
        ],
        digitModifiers: defaultDigitModifiers,
        openHotkey: KeyCombo(keyCode: kVK_ANSI_V, modifiers: [.control, .command])
    )

    /// The bindings as stored now.
    @MainActor static func current(digitModifiers: NSEvent.ModifierFlags) -> PickerBindings {
        var shortcuts: [Action: KeyCombo] = [:]
        for action in Action.allCases {
            if let shortcut = KeyboardShortcuts.getShortcut(for: action.name) {
                shortcuts[action] = KeyCombo(shortcut)
            }
        }
        return PickerBindings(
            shortcuts: shortcuts,
            digitModifiers: digitModifiers,
            openHotkey: KeyboardShortcuts.getShortcut(for: .togglePicker).map(KeyCombo.init)
        )
    }

    /// Restores every picker shortcut, the card digits modifier and the global open hotkey.
    @MainActor static func resetAll(settings: AppSettings) {
        KeyboardShortcuts.reset(Action.allCases.map(\.name) + [.togglePicker])
        settings.cardDigitModifiers = defaultDigitModifiers
    }

    /// A digit modifier set is valid when it holds at least one of ⌃ ⌥ ⌘ (⇧ alone types symbols).
    static func validDigitModifiers(_ modifiers: NSEvent.ModifierFlags?) -> NSEvent.ModifierFlags? {
        guard let modifiers else { return nil }
        let relevant = modifiers.intersection(KeyCombo.relevantModifiers)
        return relevant.isDisjoint(with: [.control, .option, .command]) ? nil : relevant
    }

    // MARK: Matching

    /// Every combo that triggers `action` with `combo` recorded. The compact actions also answer to
    /// the key's twins, so numpad users keep ⌘ keypad− / ⌘ keypad+ and ⌘= also works as ⌘+.
    static func matchingCombos(for action: Action, recorded combo: KeyCombo) -> Set<KeyCombo> {
        guard action == .compactOn || action == .compactOff else { return [combo] }
        return twins(of: combo)
    }

    /// The combo, its main-row / keypad twin, and for − and = the same key with ⇧ (= with ⇧ is +).
    static func twins(of combo: KeyCombo) -> Set<KeyCombo> {
        let pairs: [Int: Int] = [
            kVK_ANSI_Minus: kVK_ANSI_KeypadMinus, kVK_ANSI_KeypadMinus: kVK_ANSI_Minus,
            kVK_ANSI_Equal: kVK_ANSI_KeypadPlus, kVK_ANSI_KeypadPlus: kVK_ANSI_Equal,
        ]
        guard let twin = pairs[combo.keyCode] else { return [combo] }
        var result: Set<KeyCombo> = [combo, KeyCombo(keyCode: twin, modifiers: combo.modifiers)]
        if combo.keyCode == kVK_ANSI_Minus || combo.keyCode == kVK_ANSI_Equal {
            result.insert(KeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers.union(.shift)))
        }
        return result
    }

    /// The configurable action for a key press, if any.
    func action(for combo: KeyCombo) -> Action? {
        Action.allCases.first { action in
            guard let recorded = shortcuts[action] else { return false }
            return Self.matchingCombos(for: action, recorded: recorded).contains(combo)
        }
    }

    /// The card index (0–8) for a key press, if it is a digit with the card modifiers.
    func digitIndex(for combo: KeyCombo) -> Int? {
        guard combo.modifiers.rawValue == digitModifiers.rawValue else { return nil }
        return Self.digitKeyCodes.firstIndex(of: combo.keyCode)
    }

    // MARK: Conflicts

    /// Who already uses any combo `combo` would answer to as `action`'s shortcut, ignoring `action`.
    func conflict(recording combo: KeyCombo, for action: Action) -> Owner? {
        let candidate = Self.matchingCombos(for: action, recorded: combo)
        for other in Action.allCases where other != action {
            guard let recorded = shortcuts[other] else { continue }
            if !candidate.isDisjoint(with: Self.matchingCombos(for: other, recorded: recorded)) {
                return .action(other)
            }
        }
        if candidate.contains(where: { digitIndex(for: $0) != nil }) { return .digits }
        if let openHotkey, candidate.contains(openHotkey) { return .openHotkey }
        return nil
    }

    /// Who already uses a digit combo with `modifiers`.
    func conflict(digitModifiers modifiers: NSEvent.ModifierFlags) -> Owner? {
        let digits = Set(Self.digitKeyCodes.map { KeyCombo(keyCode: $0, modifiers: modifiers) })
        for action in Action.allCases {
            guard let recorded = shortcuts[action] else { continue }
            if !digits.isDisjoint(with: Self.matchingCombos(for: action, recorded: recorded)) {
                return .action(action)
            }
        }
        if let openHotkey, digits.contains(openHotkey) { return .openHotkey }
        return nil
    }

    /// Who already uses `combo` as the global open hotkey would.
    func conflict(openHotkey combo: KeyCombo) -> Owner? {
        for action in Action.allCases {
            guard let recorded = shortcuts[action] else { continue }
            if Self.matchingCombos(for: action, recorded: recorded).contains(combo) { return .action(action) }
        }
        if digitIndex(for: combo) != nil { return .digits }
        return nil
    }
}
