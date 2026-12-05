import AppKit
import CopypastaCore
import Observation
import ServiceManagement

/// User settings, persisted in UserDefaults. Changes take effect at once.
@MainActor
@Observable
final class AppSettings {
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
    }

    static let maxStripHeight: Double = 600
    static let stripHeightRange: ClosedRange<Double> = StickerMetrics.normalMinHeight...maxStripHeight
    static let defaultStripHeight: Double = StickerMetrics.normalMinHeight
    static let compactStripHeightRange: ClosedRange<Double> = StickerMetrics.compactMinHeight...maxStripHeight
    static let defaultCompactStripHeight: Double = StickerMetrics.compactMinHeight
    static let defaultBackgroundTint: Double = 0.85

    static func stripHeightRange(compact: Bool) -> ClosedRange<Double> {
        compact ? compactStripHeightRange : stripHeightRange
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
        let height = defaults.object(forKey: Key.stripHeight) as? Double ?? Self.defaultStripHeight
        stripHeight = Self.clamp(height, to: Self.stripHeightRange)
        let compactHeight =
            defaults.object(forKey: Key.compactStripHeight) as? Double ?? Self.defaultCompactStripHeight
        compactStripHeight = Self.clamp(compactHeight, to: Self.compactStripHeightRange)
        compactByDefault = defaults.bool(forKey: Key.compactByDefault)
        let tint = defaults.object(forKey: Key.backgroundTint) as? Double ?? Self.defaultBackgroundTint
        backgroundTint = Self.clamp(tint, to: 0...1)
    }

    var isPaused: Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > Date()
    }

    var maxItemBytes: Int { maxItemMegabytes * 1024 * 1024 }

    func stripHeight(compact: Bool) -> Double { compact ? compactStripHeight : stripHeight }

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
