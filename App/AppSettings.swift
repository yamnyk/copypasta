import AppKit
import CopypastaCore
import Observation
import ServiceManagement

/// User settings, persisted in UserDefaults. Changes take effect at once.
@MainActor
@Observable
final class AppSettings {
    /// How the picker looks: the sticker style, or the system look from before it.
    enum PickerStyle: String, CaseIterable, Identifiable {
        case sticker, system
        var id: String { rawValue }
    }

    enum Language: String, CaseIterable, Identifiable {
        case system, ukrainian, english
        var id: String { rawValue }

        /// The value written to the app's AppleLanguages, or nil to follow macOS.
        var appleLanguage: String? {
            switch self {
            case .system: nil
            case .ukrainian: "uk"
            case .english: "en"
            }
        }
    }

    private enum Key {
        static let historyLimit = "historyLimit"
        static let sensitiveLifetimeMinutes = "sensitiveLifetimeMinutes"
        static let maxItemMegabytes = "maxItemMegabytes"
        static let skipTransient = "skipTransient"
        /// Removed setting; its stale value is deleted at launch.
        static let legacyAppearance = "appearance"
        static let language = "appLanguage"
        static let stripHeight = "stripHeight"
        static let compactStripHeight = "compactStripHeight"
        static let compactByDefault = "compactByDefault"
        static let backgroundTint = "backgroundTint"
        static let pickerStyle = "pickerStyle"
        static let rememberLock = "rememberLock"
        static let lastLockState = "lastLockState"
        static let cardDigitModifiers = "cardDigitModifiers"
        static let whatsNewRevision = "whatsNewRevision"
        static let pickerIntroPending = "pickerIntroPending"
        static let pinCap = "pinCap"
    }

    static let maxStripHeight: Double = 600
    static let defaultBackgroundTint: Double = 0.5

    /// The smallest strip that fits the layout of `style` in normal or compact mode.
    static func minStripHeight(compact: Bool, style: PickerStyle) -> Double {
        switch style {
        case .sticker: compact ? StickerMetrics.compactMinHeight : StickerMetrics.normalMinHeight
        case .system: compact ? SystemMetrics.compactMinHeight : SystemMetrics.normalMinHeight
        }
    }

    static func stripHeightRange(compact: Bool, style: PickerStyle) -> ClosedRange<Double> {
        minStripHeight(compact: compact, style: style)...maxStripHeight
    }

    /// What a saved height may be: from the lowest minimum of any style up to the maximum, so
    /// switching styles never loses a height. The active style's minimum applies when it is used.
    private static func storedRange(compact: Bool) -> ClosedRange<Double> {
        let lowest = PickerStyle.allCases.map { minStripHeight(compact: compact, style: $0) }.min() ?? 0
        return lowest...maxStripHeight
    }

    private let defaults: UserDefaults

    var historyLimit: Int { didSet { defaults.set(historyLimit, forKey: Key.historyLimit) } }
    var sensitiveLifetimeMinutes: Int {
        didSet { defaults.set(sensitiveLifetimeMinutes, forKey: Key.sensitiveLifetimeMinutes) }
    }
    var maxItemMegabytes: Int { didSet { defaults.set(maxItemMegabytes, forKey: Key.maxItemMegabytes) } }
    var skipTransient: Bool { didSet { defaults.set(skipTransient, forKey: Key.skipTransient) } }
    var language: Language {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
            Self.applyLanguage(language, defaults: defaults)
        }
    }
    var stripHeight: Double { didSet { defaults.set(stripHeight, forKey: Key.stripHeight) } }
    var compactStripHeight: Double {
        didSet { defaults.set(compactStripHeight, forKey: Key.compactStripHeight) }
    }
    /// The picker opens in compact mode (hint bar hidden, smaller cards).
    var compactByDefault: Bool { didSet { defaults.set(compactByDefault, forKey: Key.compactByDefault) } }
    /// How black the picker background is, 0...1, laid over the blur.
    var backgroundTint: Double {
        didSet { defaults.set(backgroundTint, forKey: Key.backgroundTint) }
    }
    var pickerStyle: PickerStyle { didSet { defaults.set(pickerStyle.rawValue, forKey: Key.pickerStyle) } }
    /// The picker's lock carries over from one opening to the next.
    var rememberLock: Bool { didSet { defaults.set(rememberLock, forKey: Key.rememberLock) } }
    /// The lock state the picker had last; used only while `rememberLock` is on.
    var lastLockState: Bool { didSet { defaults.set(lastLockState, forKey: Key.lastLockState) } }
    /// The modifiers that, with 1–9, jump to a card. Always holds at least one of ⌃ ⌥ ⌘.
    var cardDigitModifiers: NSEvent.ModifierFlags {
        didSet { defaults.set(Int(cardDigitModifiers.rawValue), forKey: Key.cardDigitModifiers) }
    }
    /// The last "What's new" revision this user saw (nil: never launched this or a later build).
    var whatsNewRevision: Int? { didSet { defaults.set(whatsNewRevision, forKey: Key.whatsNewRevision) } }
    /// A fresh install still has to see the picker intro step of onboarding.
    var pickerIntroPending: Bool { didSet { defaults.set(pickerIntroPending, forKey: Key.pickerIntroPending) } }

    /// The most items that can be pinned (1–9). The cap enforced is also at most half the history
    /// size, see `PinPolicy.effectiveCap`.
    var pinCap: Int { didSet { defaults.set(pinCap, forKey: Key.pinCap) } }

    var effectivePinCap: Int { PinPolicy.effectiveCap(setting: pinCap, historyLimit: historyLimit) }

    /// Capture is paused until this date (`distantFuture` = until resumed). Not persisted.
    var pausedUntil: Date?

    /// The language active in this process (changing `language` needs a restart).
    let launchLanguage: Language

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        historyLimit = HistoryLimit.clamp(
            defaults.object(forKey: Key.historyLimit) as? Int ?? HistoryLimit.defaultValue)
        sensitiveLifetimeMinutes = Self.clamp(
            defaults.object(forKey: Key.sensitiveLifetimeMinutes) as? Int
                ?? SettingRanges.defaultSensitiveLifetimeMinutes,
            to: SettingRanges.sensitiveLifetimeMinutes
        )
        maxItemMegabytes = Self.clamp(
            defaults.object(forKey: Key.maxItemMegabytes) as? Int ?? SettingRanges.defaultMaxItemMegabytes,
            to: SettingRanges.maxItemMegabytes
        )
        skipTransient = defaults.bool(forKey: Key.skipTransient)
        defaults.removeObject(forKey: Key.legacyAppearance)
        let language = Language(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .ukrainian
        self.language = language
        launchLanguage = language
        let style = PickerStyle(rawValue: defaults.string(forKey: Key.pickerStyle) ?? "") ?? .sticker
        pickerStyle = style
        let height =
            defaults.object(forKey: Key.stripHeight) as? Double ?? Self.minStripHeight(compact: false, style: style)
        stripHeight = Self.clamp(height, to: Self.storedRange(compact: false))
        let compactHeight =
            defaults.object(forKey: Key.compactStripHeight) as? Double
            ?? Self.minStripHeight(compact: true, style: style)
        compactStripHeight = Self.clamp(compactHeight, to: Self.storedRange(compact: true))
        compactByDefault = defaults.bool(forKey: Key.compactByDefault)
        let tint = defaults.object(forKey: Key.backgroundTint) as? Double ?? Self.defaultBackgroundTint
        backgroundTint = Self.clamp(tint, to: 0...1)
        rememberLock = defaults.bool(forKey: Key.rememberLock)
        lastLockState = defaults.bool(forKey: Key.lastLockState)
        let storedDigits = (defaults.object(forKey: Key.cardDigitModifiers) as? Int).map {
            NSEvent.ModifierFlags(rawValue: UInt($0))
        }
        cardDigitModifiers = PickerBindings.validDigitModifiers(storedDigits) ?? PickerBindings.defaultDigitModifiers
        whatsNewRevision = defaults.object(forKey: Key.whatsNewRevision) as? Int
        pickerIntroPending = defaults.bool(forKey: Key.pickerIntroPending)
        pinCap = Self.clamp(
            defaults.object(forKey: Key.pinCap) as? Int ?? SettingRanges.defaultPinCap, to: SettingRanges.pinCap)
    }

    var isPaused: Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > Date()
    }

    var maxItemBytes: Int { maxItemMegabytes * 1024 * 1024 }

    /// The height to open at: the saved one for the mode, raised to the active style's minimum.
    func stripHeight(compact: Bool) -> Double {
        let saved = compact ? compactStripHeight : stripHeight
        return Self.clamp(saved, to: Self.stripHeightRange(compact: compact, style: pickerStyle))
    }

    /// Resets the mode's height to the active style's minimum.
    func resetStripHeight(compact: Bool) {
        setStripHeight(Self.minStripHeight(compact: compact, style: pickerStyle), compact: compact)
    }

    func setStripHeight(_ height: Double, compact: Bool) {
        if compact { compactStripHeight = height } else { stripHeight = height }
    }

    // MARK: Launch at login

    var launchAtLogin: Bool {
        get {
            access(keyPath: \.launchAtLoginToken)
            return SMAppService.mainApp.status == .enabled
        }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                    if SMAppService.mainApp.status == .requiresApproval {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                NSLog("copypasta: launch at login change failed: %@", error.localizedDescription)
            }
            withMutation(keyPath: \.launchAtLoginToken) { launchAtLoginToken += 1 }
        }
    }

    /// Bumped to make SwiftUI re-read `launchAtLogin`.
    private var launchAtLoginToken = 0

    // MARK: Language

    /// Called once at launch, before any UI: Ukrainian is the default unless the user chose otherwise.
    static func applyLaunchLanguage(defaults: UserDefaults = .standard) {
        let language = Language(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .ukrainian
        applyLanguage(language, defaults: defaults)
    }

    private static func applyLanguage(_ language: Language, defaults: UserDefaults) {
        if let code = language.appleLanguage {
            defaults.set([code], forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: "AppleLanguages")
        }
    }

    private static func clamp<T: Comparable>(_ value: T, to range: ClosedRange<T>) -> T {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
