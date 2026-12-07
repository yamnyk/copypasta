import AppKit
import Carbon.HIToolbox
import CopypastaCore
import Foundation
import SwiftUI
import Testing

@testable import copypasta

@MainActor
@Suite struct PinAndEditBindingsTests {
    private func combo(_ key: Int, _ modifiers: NSEvent.ModifierFlags) -> KeyCombo {
        KeyCombo(keyCode: key, modifiers: modifiers)
    }

    @Test func defaultPinAndEditKeys() {
        #expect(PickerKey.action(keyCode: kVK_ANSI_P, modifiers: .command) == .pin)
        #expect(PickerKey.action(keyCode: kVK_ANSI_E, modifiers: .command) == .edit)
        #expect(PickerKey.action(keyCode: kVK_ANSI_P, modifiers: []) == nil)
    }

    @Test func customPinAndEditKeys() {
        var bindings = PickerBindings.defaults
        bindings.shortcuts[.pin] = combo(kVK_ANSI_K, [.command, .option])
        bindings.shortcuts[.edit] = nil
        #expect(PickerKey.action(keyCode: kVK_ANSI_K, modifiers: [.command, .option], bindings: bindings) == .pin)
        #expect(PickerKey.action(keyCode: kVK_ANSI_P, modifiers: .command, bindings: bindings) == nil)
        #expect(PickerKey.action(keyCode: kVK_ANSI_E, modifiers: .command, bindings: bindings) == nil)
    }

    @Test func pinAndEditConflicts() {
        let bindings = PickerBindings.defaults
        #expect(bindings.conflict(recording: combo(kVK_ANSI_P, .command), for: .lock) == .action(.pin))
        #expect(bindings.conflict(recording: combo(kVK_ANSI_E, .command), for: .delete) == .action(.edit))
        #expect(bindings.conflict(recording: combo(kVK_ANSI_L, .command), for: .pin) == .action(.lock))
        #expect(bindings.conflict(recording: combo(kVK_ANSI_1, .command), for: .edit) == .digits)
        #expect(bindings.conflict(recording: combo(kVK_ANSI_E, .command), for: .edit) == nil)
    }
}

@MainActor
@Suite struct EditFlowTests {
    @Test func everyClosePathIsBlockedWhileEditing() {
        #expect(!PickerFlow.canClose(editing: true))
        #expect(PickerFlow.canClose(editing: false))
    }

    @Test func onlySaveAndCancelBelongToThePickerWhileEditing() {
        #expect(PickerFlow.editKey(keyCode: kVK_Return, modifiers: .command) == .save)
        #expect(PickerFlow.editKey(keyCode: kVK_ANSI_KeypadEnter, modifiers: .command) == .save)
        #expect(PickerFlow.editKey(keyCode: kVK_Escape, modifiers: []) == .cancel)
        #expect(PickerFlow.editKey(keyCode: kVK_Return, modifiers: []) == nil)
        #expect(PickerFlow.editKey(keyCode: kVK_Return, modifiers: [.command, .shift]) == nil)
        #expect(PickerFlow.editKey(keyCode: kVK_LeftArrow, modifiers: []) == nil)
        #expect(PickerFlow.editKey(keyCode: kVK_ANSI_P, modifiers: .command) == nil)
    }

    @Test func stateResetEndsAnEdit() {
        let state = PickerState()
        let item = ClipSummary(
            id: UUID(), kind: .text, createdAt: Date(), lastCopiedAt: Date(), sourceBundleID: nil,
            isSensitive: false, expiresAt: nil, previewText: "a", thumbnail: nil, byteSize: 1)
        state.beginEdit(item, text: "a")
        #expect(state.isEditing && state.editText == "a")
        state.reset()
        #expect(!state.isEditing && state.editText.isEmpty && state.editError == nil)
    }

    @Test func refusalMessagesExistForEveryFailure() {
        let failures: [ClipEditing.Failure] = [
            .notEditable, .kindChanged(from: .link, into: .text), .kindChanged(from: .color, into: .text),
            .kindChanged(from: .text, into: .link), .duplicatesSensitive, .empty, .notFound, .storage("x"),
        ]
        for failure in failures { #expect(!PickerController.message(for: failure).isEmpty) }
    }

    @Test func editableKindsOnCards() {
        func item(_ kind: ClipKind, sensitive: Bool = false) -> ClipSummary {
            ClipSummary(
                id: UUID(), kind: kind, createdAt: Date(), lastCopiedAt: Date(), sourceBundleID: nil,
                isSensitive: sensitive, expiresAt: nil, previewText: "a", thumbnail: nil, byteSize: 1)
        }
        #expect(item(.text).isEditable && item(.link).isEditable && item(.color).isEditable)
        #expect(!item(.richText).isEditable && !item(.image).isEditable && !item(.file).isEditable)
        #expect(!item(.text, sensitive: true).isEditable)
    }
}

@MainActor
@Suite struct PinSettingsTests {
    private func defaults() throws -> UserDefaults {
        let name = "copypasta.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func pinCapDefaultsClampsAndPersists() throws {
        let store = try defaults()
        let settings = AppSettings(defaults: store)
        #expect(settings.pinCap == 5)
        #expect(settings.effectivePinCap == 5)
        settings.pinCap = 9
        settings.historyLimit = 10
        #expect(settings.effectivePinCap == 5)
        #expect(AppSettings(defaults: store).pinCap == 9)
        store.set(42, forKey: "pinCap")
        #expect(AppSettings(defaults: store).pinCap == 9)
    }

    @Test func capHitToastExplainsWhatToDo() {
        #expect(AppModel.pinLimitMessage(cap: 5).contains("5"))
        #expect(AppModel.pinLimitMessage(cap: 0) != AppModel.pinLimitMessage(cap: 5))
    }
}

@MainActor
@Suite struct IntroTests {
    @Test func introWindowsOpenOneAfterTheOther() {
        #expect(IntroSequence.steps(intro: .whatsNew, needsOnboarding: true) == [.whatsNew, .onboarding])
        #expect(IntroSequence.steps(intro: .whatsNew, needsOnboarding: false) == [.whatsNew])
        #expect(IntroSequence.steps(intro: .onboardingStep, needsOnboarding: true) == [.onboarding])
        #expect(IntroSequence.steps(intro: .none, needsOnboarding: false).isEmpty)
    }

    @Test func introWindowStaysUntilClosed() {
        let window = IntroWindow.make(width: 100, height: 100, rootView: EmptyView())
        #expect(window.level == .floating)
        #expect(!window.hidesOnDeactivate)
        #expect(!window.isReleasedWhenClosed)
    }

    @Test func releaseNotesNewestFirst() {
        let releases = ReleaseNotes.all
        #expect(releases.first?.revision == LaunchIntro.currentRevision)
        #expect(releases.map(\.revision) == releases.map(\.revision).sorted(by: >))
        #expect(releases.allSatisfy { !$0.points.isEmpty })
    }
}
