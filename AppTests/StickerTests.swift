import AppKit
import Foundation
import KeyboardShortcuts
import Testing

@testable import copypasta

@MainActor
@Suite struct StickerSettingsTests {
    private func defaults() throws -> UserDefaults {
        let name = "copypasta.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func oldStripHeightIsRaisedToTheNewMinimum() throws {
        let store = try defaults()
        store.set(290.0, forKey: "stripHeight")
        let settings = AppSettings(defaults: store)
        #expect(settings.pickerStyle == .sticker)
        #expect(settings.stripHeight(compact: false) == StickerMetrics.normalMinHeight)
    }

    @Test func compactDefaultsAndClamping() throws {
        let store = try defaults()
        let settings = AppSettings(defaults: store)
        #expect(settings.stripHeight(compact: true) == StickerMetrics.compactMinHeight)
        #expect(settings.compactByDefault == false)
        #expect(StickerMetrics.compactMinHeight < StickerMetrics.normalMinHeight)

        store.set(10.0, forKey: "compactStripHeight")
        store.set(true, forKey: "compactByDefault")
        let reloaded = AppSettings(defaults: store)
        #expect(reloaded.stripHeight(compact: true) == StickerMetrics.compactMinHeight)
        #expect(reloaded.compactByDefault)
    }

    @Test func pickerStyleDefaultsToStickerAndPersists() throws {
        let store = try defaults()
        let settings = AppSettings(defaults: store)
        #expect(settings.pickerStyle == .sticker)
        settings.pickerStyle = .system
        #expect(AppSettings(defaults: store).pickerStyle == .system)
    }

    @Test func systemStyleIsSmallerThanSticker() {
        #expect(SystemMetrics.normalMinHeight < StickerMetrics.normalMinHeight)
        #expect(SystemMetrics.compactMinHeight < StickerMetrics.compactMinHeight)
        #expect(SystemMetrics.compactMinHeight < SystemMetrics.normalMinHeight)
    }

    @Test func savedHeightSurvivesStyleSwitches() throws {
        let store = try defaults()
        store.set(SystemMetrics.normalMinHeight + 5, forKey: "stripHeight")
        let settings = AppSettings(defaults: store)
        settings.pickerStyle = .system
        #expect(settings.stripHeight(compact: false) == SystemMetrics.normalMinHeight + 5)
        settings.pickerStyle = .sticker
        #expect(settings.stripHeight(compact: false) == StickerMetrics.normalMinHeight)
        settings.pickerStyle = .system
        #expect(settings.stripHeight(compact: false) == SystemMetrics.normalMinHeight + 5)
    }

    @Test func backgroundTintDefaultAndClamp() throws {
        let store = try defaults()
        #expect(AppSettings(defaults: store).backgroundTint == 0.5)
        store.set(1.7, forKey: "backgroundTint")
        #expect(AppSettings(defaults: store).backgroundTint == 1)
        store.set(-0.3, forKey: "backgroundTint")
        #expect(AppSettings(defaults: store).backgroundTint == 0)
    }

    @Test func legacyAppearanceKeyIsRemoved() throws {
        let store = try defaults()
        store.set("dark", forKey: "appearance")
        _ = AppSettings(defaults: store)
        #expect(store.object(forKey: "appearance") == nil)
    }

    @Test func resetEndsPreview() {
        let state = PickerState()
        state.isPreview = true
        state.reset()
        #expect(!state.isPreview)
    }

    @Test func pickerStateTakesCompactFromReset() {
        let state = PickerState()
        state.reset(compact: true)
        #expect(state.isCompact)
        state.reset(compact: false)
        #expect(!state.isCompact)
    }
}

@MainActor
@Suite struct StickerStyleTests {
    @Test func bundledDisplayFontRegisters() {
        let appBundle = Bundle(for: AppModel.self)
        Sticker.registerFonts(bundle: appBundle)
        #expect(NSFont(name: Sticker.displayFontName, size: 12) != nil)
    }

    @Test func tiltAlternatesLikeTheLandingPage() {
        #expect(StickerMetrics.tilt(index: 0).degrees == -1.2)
        #expect(StickerMetrics.tilt(index: 1).degrees == 1)
    }
}
