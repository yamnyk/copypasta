import AppKit
import Carbon.HIToolbox
import CopypastaCore
import Foundation
import SwiftUI
import Testing

@testable import copypasta

@Suite struct PickerFilterTests {
    private func item(_ text: String, sensitive: Bool = false) -> ClipSummary {
        ClipSummary(
            id: UUID(), kind: .text, createdAt: Date(), lastCopiedAt: Date(), sourceBundleID: nil,
            isSensitive: sensitive, expiresAt: nil, previewText: text, thumbnail: nil, byteSize: text.utf8.count
        )
    }

    @Test func emptyQueryKeepsAll() {
        let items = [item("a"), item("b", sensitive: true)]
        #expect(PickerFilter.apply(query: "  ", to: items).count == 2)
    }

    @Test func caseAndDiacriticInsensitive() {
        let items = [item("Café Noir"), item("Привіт світ"), item("other")]
        #expect(PickerFilter.apply(query: "cafe", to: items).map(\.previewText) == ["Café Noir"])
        #expect(PickerFilter.apply(query: "ПРИВІТ", to: items).map(\.previewText) == ["Привіт світ"])
    }

    @Test func sensitiveNeverMatches() {
        let items = [item("hunter2", sensitive: true)]
        #expect(PickerFilter.apply(query: "hunter", to: items).isEmpty)
    }
}

@Suite struct PickerKeyTests {
    @Test func navigationAndPaste() {
        #expect(PickerKey.action(keyCode: kVK_LeftArrow, modifiers: []) == .previous)
        #expect(PickerKey.action(keyCode: kVK_DownArrow, modifiers: []) == .next)
        #expect(PickerKey.action(keyCode: kVK_Return, modifiers: []) == .paste(plainText: false))
        #expect(PickerKey.action(keyCode: kVK_Return, modifiers: .shift) == .paste(plainText: true))
        #expect(PickerKey.action(keyCode: kVK_Escape, modifiers: []) == .escape)
    }

    @Test func commandDigitsByKeyCode() {
        #expect(PickerKey.action(keyCode: kVK_ANSI_1, modifiers: .command) == .select(index: 0))
        #expect(PickerKey.action(keyCode: kVK_ANSI_9, modifiers: .command) == .select(index: 8))
        #expect(PickerKey.action(keyCode: kVK_ANSI_1, modifiers: []) == nil)
    }

    @Test func compactKeys() {
        #expect(PickerKey.action(keyCode: kVK_ANSI_Minus, modifiers: .command) == .compact(true))
        #expect(PickerKey.action(keyCode: kVK_ANSI_KeypadMinus, modifiers: .command) == .compact(true))
        #expect(PickerKey.action(keyCode: kVK_ANSI_Equal, modifiers: .command) == .compact(false))
        #expect(PickerKey.action(keyCode: kVK_ANSI_Equal, modifiers: [.command, .shift]) == .compact(false))
        #expect(PickerKey.action(keyCode: kVK_ANSI_KeypadPlus, modifiers: .command) == .compact(false))
        #expect(PickerKey.action(keyCode: kVK_ANSI_Minus, modifiers: []) == nil)
        #expect(PickerKey.action(keyCode: kVK_ANSI_KeypadMinus, modifiers: []) == nil)
        #expect(PickerKey.action(keyCode: kVK_ANSI_Equal, modifiers: .shift) == nil)
    }

    @Test func deleteNeedsCommand() {
        #expect(PickerKey.action(keyCode: kVK_Delete, modifiers: .command) == .delete)
        #expect(PickerKey.action(keyCode: kVK_Delete, modifiers: []) == nil)
    }

    @Test func typingGoesToSearch() {
        #expect(PickerKey.action(keyCode: kVK_ANSI_A, modifiers: []) == nil)
    }
}

@Suite struct ColorHexTests {
    @Test func parses() {
        #expect(Color(hex: "#FF0000") != nil)
        #expect(Color(hex: "#FF000080") != nil)
        #expect(Color(hex: "FF0000") == nil)
        #expect(Color(hex: "#GG0000") == nil)
    }
}
