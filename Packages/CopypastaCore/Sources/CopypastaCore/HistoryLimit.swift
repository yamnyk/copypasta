/// Allowed history sizes.
public enum HistoryLimit {
    public static let presets = [10, 20, 50, 100]
    public static let range = 1...500
    public static let defaultValue = 50

    public static func clamp(_ value: Int) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}

/// Allowed values for the other numeric settings.
public enum SettingRanges {
    /// Sensitive item lifetime in minutes: 1 minute to 24 hours.
    public static let sensitiveLifetimeMinutes = 1...1440
    public static let defaultSensitiveLifetimeMinutes = 30
    /// Maximum stored item size in megabytes.
    public static let maxItemMegabytes = 1...100
    public static let defaultMaxItemMegabytes = 10
    /// Most pinned items allowed (the setting). 9 keeps every pin on a ⌘1–9 slot.
    public static let pinCap = 1...9
    public static let defaultPinCap = 5
    /// Raising the pin cap above this asks for confirmation: more pins crowd the strip.
    public static let pinCapWarningThreshold = 5
}
