/// Fixed identifiers shared by the app and its core logic.
public enum AppIdentity {
    /// The product name. Always lowercase.
    public static let name = "copypasta"
    /// Bundle identifier of the app.
    public static let bundleID = "site.yamnyk.copypasta"
    /// Pasteboard type copypasta adds to its own writes so the monitor can skip them.
    public static let ownPasteboardMarker = "site.yamnyk.copypasta"
}
