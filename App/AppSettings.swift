import AppKit
import CopypastaCore
import Observation
import ServiceManagement

/// User settings, persisted in UserDefaults. Changes take effect at once.
@MainActor
@Observable
final class AppSettings {
    enum Appearance: String, CaseIterable, Identifiable {
        case system, light, dark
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
        static let appearance = "appearance"
        static let language = "appLanguage"
        static let stripHeight = "stripHeight"
    }

    static let stripHeightRange: ClosedRange<Double> = 220...600
    static let defaultStripHeight: Double = 290

    private let defaults: UserDefaults

    var historyLimit: Int { didSet { defaults.set(historyLimit, forKey: Key.historyLimit) } }
    var sensitiveLifetimeMinutes: Int {
        didSet { defaults.set(sensitiveLifetimeMinutes, forKey: Key.sensitiveLifetimeMinutes) }
    }
    var maxItemMegabytes: Int { didSet { defaults.set(maxItemMegabytes, forKey: Key.maxItemMegabytes) } }
    var skipTransient: Bool { didSet { defaults.set(skipTransient, forKey: Key.skipTransient) } }
    var appearance: Appearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: Key.appearance)
            applyAppearance()
        }
    }
    var language: Language {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
            Self.applyLanguage(language, defaults: defaults)
        }
    }
    var stripHeight: Double { didSet { defaults.set(stripHeight, forKey: Key.stripHeight) } }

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
        appearance = Appearance(rawValue: defaults.string(forKey: Key.appearance) ?? "") ?? .system
        let language = Language(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .ukrainian
        self.language = language
        launchLanguage = language
        let height = defaults.object(forKey: Key.stripHeight) as? Double ?? Self.defaultStripHeight
        stripHeight = min(max(height, Self.stripHeightRange.lowerBound), Self.stripHeightRange.upperBound)
    }

    var isPaused: Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > Date()
    }

    var maxItemBytes: Int { maxItemMegabytes * 1024 * 1024 }

    func applyAppearance() {
        switch appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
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

    private static func clamp(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
