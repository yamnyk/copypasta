import AppKit
import Carbon.HIToolbox
import Foundation
import Testing

@testable import copypasta

/// Issue #11: the strip spans the full screen width, over a side Dock, and stays above a bottom Dock.
@MainActor
@Suite struct StripFrameTests {
    private let screen = NSRect(x: 0, y: 0, width: 1920, height: 1080)

    @Test func dockOnTheLeft() {
        let visible = NSRect(x: 70, y: 0, width: 1850, height: 1055)
        let frame = PickerController.stripFrame(screenFrame: screen, visibleFrame: visible, height: 300)
        #expect(frame == NSRect(x: 0, y: 0, width: 1920, height: 300))
    }

    @Test func dockOnTheRight() {
        let visible = NSRect(x: 0, y: 0, width: 1850, height: 1055)
        let frame = PickerController.stripFrame(screenFrame: screen, visibleFrame: visible, height: 300)
        #expect(frame == NSRect(x: 0, y: 0, width: 1920, height: 300))
    }

    @Test func dockAtTheBottom() {
        let visible = NSRect(x: 0, y: 80, width: 1920, height: 975)
        let frame = PickerController.stripFrame(screenFrame: screen, visibleFrame: visible, height: 300)
        #expect(frame == NSRect(x: 0, y: 80, width: 1920, height: 300))
    }

    @Test func dockHidden() {
        let visible = NSRect(x: 0, y: 4, width: 1920, height: 1051)
        let frame = PickerController.stripFrame(screenFrame: screen, visibleFrame: visible, height: 300)
        #expect(frame == NSRect(x: 0, y: 4, width: 1920, height: 300))
    }

    @Test func secondDisplayOffsetAndHeightCap() {
        let second = NSRect(x: 1920, y: -200, width: 1280, height: 800)
        let visible = NSRect(x: 1990, y: -200, width: 1210, height: 775)
        let frame = PickerController.stripFrame(screenFrame: second, visibleFrame: visible, height: 900)
        #expect(frame == NSRect(x: 1920, y: -200, width: 1280, height: 775 * 0.8))
    }
}

@MainActor
@Suite struct PickerBindingsTests {
    private func combo(_ key: Int, _ modifiers: NSEvent.ModifierFlags) -> KeyCombo {
        KeyCombo(keyCode: key, modifiers: modifiers)
    }

    @Test func defaultsMatchTodaysKeysPlusLock() {
        #expect(PickerKey.action(keyCode: kVK_ANSI_L, modifiers: .command) == .lock)
        #expect(PickerKey.action(keyCode: kVK_Return, modifiers: .shift) == .paste(plainText: true))
        #expect(PickerKey.action(keyCode: kVK_ANSI_KeypadEnter, modifiers: []) == .paste(plainText: false))
        #expect(PickerKey.action(keyCode: kVK_ANSI_L, modifiers: []) == nil)
    }

    @Test func customBindingsReplaceDefaults() {
        var bindings = PickerBindings.defaults
        bindings.shortcuts[.lock] = combo(kVK_ANSI_K, [.command, .option])
        bindings.shortcuts[.delete] = combo(kVK_ANSI_D, [.control])
        #expect(PickerKey.action(keyCode: kVK_ANSI_K, modifiers: [.command, .option], bindings: bindings) == .lock)
        #expect(PickerKey.action(keyCode: kVK_ANSI_L, modifiers: .command, bindings: bindings) == nil)
        #expect(PickerKey.action(keyCode: kVK_ANSI_D, modifiers: .control, bindings: bindings) == .delete)
        #expect(PickerKey.action(keyCode: kVK_Delete, modifiers: .command, bindings: bindings) == nil)
    }

    @Test func clearedActionDoesNothing() {
        var bindings = PickerBindings.defaults
        bindings.shortcuts[.lock] = nil
        #expect(PickerKey.action(keyCode: kVK_ANSI_L, modifiers: .command, bindings: bindings) == nil)
    }

    @Test func compactTwinsFollowTheRecordedKey() {
        var bindings = PickerBindings.defaults
        bindings.shortcuts[.compactOn] = combo(kVK_ANSI_Minus, .option)
        bindings.shortcuts[.compactOff] = combo(kVK_ANSI_Equal, .option)
        #expect(
            PickerKey.action(keyCode: kVK_ANSI_KeypadMinus, modifiers: .option, bindings: bindings) == .compact(true))
        #expect(
            PickerKey.action(keyCode: kVK_ANSI_KeypadPlus, modifiers: .option, bindings: bindings) == .compact(false))
        #expect(
            PickerKey.action(keyCode: kVK_ANSI_Equal, modifiers: [.option, .shift], bindings: bindings)
                == .compact(false))
        #expect(PickerKey.action(keyCode: kVK_ANSI_Minus, modifiers: .command, bindings: bindings) == nil)
    }

    @Test func digitModifierIsConfigurable() {
        var bindings = PickerBindings.defaults
        bindings.digitModifiers = [.option]
        #expect(PickerKey.action(keyCode: kVK_ANSI_3, modifiers: .option, bindings: bindings) == .select(index: 2))
        #expect(PickerKey.action(keyCode: kVK_ANSI_3, modifiers: .command, bindings: bindings) == nil)
    }

    @Test func digitModifiersNeedControlOptionOrCommand() {
        #expect(PickerBindings.validDigitModifiers([.shift]) == nil)
        #expect(PickerBindings.validDigitModifiers([]) == nil)
        #expect(PickerBindings.validDigitModifiers([.shift, .control]) == [.shift, .control])
        #expect(PickerBindings.validDigitModifiers(nil) == nil)
    }

    @Test func recordingADuplicateIsRejected() {
        let bindings = PickerBindings.defaults
        #expect(bindings.conflict(recording: combo(kVK_ANSI_L, .command), for: .delete) == .action(.lock))
        #expect(bindings.conflict(recording: combo(kVK_ANSI_L, .command), for: .lock) == nil)
        #expect(bindings.conflict(recording: combo(kVK_ANSI_5, .command), for: .lock) == .digits)
        #expect(bindings.conflict(recording: combo(kVK_ANSI_V, [.control, .command]), for: .lock) == .openHotkey)
        #expect(bindings.conflict(recording: combo(kVK_ANSI_K, .command), for: .lock) == nil)
    }

    @Test func conflictsCountCompactTwins() {
        let bindings = PickerBindings.defaults
        // ⌘ keypad+ already turns compact off.
        #expect(bindings.conflict(recording: combo(kVK_ANSI_KeypadPlus, .command), for: .lock) == .action(.compactOff))
        // Recording ⌘= for compact on would also claim ⌘+ and ⌘ keypad+.
        #expect(bindings.conflict(recording: combo(kVK_ANSI_Equal, .command), for: .compactOn) == .action(.compactOff))
    }

    @Test func digitAndOpenHotkeyConflicts() {
        var bindings = PickerBindings.defaults
        bindings.shortcuts[.lock] = combo(kVK_ANSI_4, .option)
        #expect(bindings.conflict(digitModifiers: .option) == .action(.lock))
        #expect(bindings.conflict(digitModifiers: [.control, .option]) == nil)
        #expect(bindings.conflict(openHotkey: combo(kVK_ANSI_4, .option)) == .action(.lock))
        #expect(bindings.conflict(openHotkey: combo(kVK_ANSI_2, .command)) == .digits)
        #expect(bindings.conflict(openHotkey: combo(kVK_ANSI_B, [.control, .command])) == nil)
    }

    @Test func storedDefaultsMatchTheDefaultSnapshot() {
        for action in PickerBindings.Action.allCases {
            let stored = action.name.defaultShortcut.map(KeyCombo.init)
            #expect(stored == PickerBindings.defaults.shortcuts[action])
        }
    }
}

@Suite struct PickerFlowTests {
    @Test func escapeLeavesSearchThenCloses() {
        #expect(PickerFlow.escape(searchFocused: true, query: "abc") == .unfocusSearch)
        #expect(PickerFlow.escape(searchFocused: false, query: "abc") == .close)
        #expect(PickerFlow.escape(searchFocused: true, query: "") == .close)
    }

    @Test func lockBlocksClickOutsideAndPasteClosing() {
        #expect(PickerFlow.closesOnClickOutside(locked: false))
        #expect(!PickerFlow.closesOnClickOutside(locked: true))
        #expect(PickerFlow.closesAfterPaste(locked: false))
        #expect(!PickerFlow.closesAfterPaste(locked: true))
    }

    @Test func rememberedLock() {
        #expect(PickerFlow.initialLock(remember: true, last: true))
        #expect(!PickerFlow.initialLock(remember: false, last: true))
        #expect(!PickerFlow.initialLock(remember: true, last: false))
    }

    @Test func typingReturnsToSearch() {
        #expect(PickerFlow.typedText("a", modifiers: []) == "a")
        #expect(PickerFlow.typedText("Ж", modifiers: .shift) == "Ж")
        #expect(PickerFlow.typedText("a", modifiers: .command) == nil)
        #expect(PickerFlow.typedText("a", modifiers: .control) == nil)
        #expect(PickerFlow.typedText("\u{F702}", modifiers: .function) == nil)
        #expect(PickerFlow.typedText("\t", modifiers: []) == nil)
        #expect(PickerFlow.typedText(nil, modifiers: []) == nil)
    }
}

@MainActor
@Suite struct LockSettingsTests {
    private func freshDefaults() throws -> UserDefaults {
        let name = "copypasta.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func lockSettingsPersist() throws {
        let defaults = try freshDefaults()
        let settings = AppSettings(defaults: defaults)
        #expect(!settings.rememberLock)
        #expect(settings.cardDigitModifiers == .command)
        settings.rememberLock = true
        settings.lastLockState = true
        settings.cardDigitModifiers = [.control, .option]
        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.rememberLock)
        #expect(reloaded.lastLockState)
        #expect(reloaded.cardDigitModifiers == [.control, .option])
    }

    @Test func invalidStoredDigitModifiersFallBack() throws {
        let defaults = try freshDefaults()
        defaults.set(Int(NSEvent.ModifierFlags.shift.rawValue), forKey: "cardDigitModifiers")
        #expect(AppSettings(defaults: defaults).cardDigitModifiers == .command)
    }
}

@Suite struct LaunchIntroTests {
    @Test func freshInstallGetsOnboardingStep() {
        #expect(
            LaunchIntro.decide(storedRevision: nil, dbExists: false, launchedBefore: false, current: 1)
                == .onboardingStep)
    }

    @Test func updateGetsWhatsNewOnce() {
        #expect(LaunchIntro.decide(storedRevision: nil, dbExists: true, launchedBefore: false, current: 1) == .whatsNew)
        #expect(LaunchIntro.decide(storedRevision: nil, dbExists: false, launchedBefore: true, current: 1) == .whatsNew)
        #expect(LaunchIntro.decide(storedRevision: 1, dbExists: true, launchedBefore: true, current: 1) == .none)
        #expect(LaunchIntro.decide(storedRevision: 1, dbExists: true, launchedBefore: true, current: 2) == .whatsNew)
    }
}
