import Foundation

/// Rules for sensitive items: when they expire and when the system clipboard must be cleared.
public enum SensitiveLifecycle {
    public static func expiry(from now: Date, lifetimeMinutes: Int) -> Date {
        now.addingTimeInterval(TimeInterval(lifetimeMinutes) * 60)
    }

    /// The clipboard is cleared only if it still holds exactly the item being deleted:
    /// nothing has been copied since copypasta recorded that item.
    public static func shouldClearClipboard(
        deletedItemID: UUID,
        clipboardItemID: UUID?,
        currentChangeCount: Int,
        recordedChangeCount: Int?
    ) -> Bool {
        clipboardItemID == deletedItemID && recordedChangeCount == currentChangeCount
    }

    /// Countdown text: `m:ss` (or `h:mm:ss`), or `N` plus the seconds suffix under a minute.
    public static func countdown(until expiry: Date, now: Date, secondsSuffix: String = "s") -> String {
        let seconds = max(0, Int(expiry.timeIntervalSince(now).rounded(.up)))
        if seconds < 60 { return "\(seconds)\(secondsSuffix)" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let rest = seconds % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, rest) }
        return String(format: "%d:%02d", minutes, rest)
    }
}
