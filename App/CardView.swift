import AppKit
import CopypastaCore
import SwiftUI

/// One history card. Square, about 220 pt, per the design brief.
struct CardView: View {
    let item: ClipSummary
    let index: Int
    /// The current search; matches are marked yellow.
    let query: String
    let isSelected: Bool
    let isRevealed: Bool
    let store: ItemStore?
    let model: AppModel
    let onToggleReveal: () -> Void

    @State private var isHovered = false
    static let side: CGFloat = 220

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            footer
        }
        .padding(12)
        .frame(width: Self.side, height: Self.side)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(borderColor, lineWidth: isSelected ? 3 : 1)
        }
        .onHover { isHovered = $0 }
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var borderColor: Color {
        if isSelected { return .accentColor }
        return isHovered ? Color.accentColor.opacity(0.4) : Color.primary.opacity(0.1)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 6) {
            if item.isSensitive {
                Image(systemName: "star.fill").foregroundStyle(Color(red: 1, green: 0.15, blue: 0.2))
                Image(systemName: "lock.fill").foregroundStyle(.secondary).font(.caption)
            }
            if let icon = AppIconCache.icon(for: item.sourceBundleID) {
                Image(nsImage: icon).resizable().frame(width: 16, height: 16)
            }
            Text(item.kind.title)
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())
            Spacer(minLength: 0)
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(RelativeTime.string(for: item.lastCopiedAt, now: context.date))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if item.isSensitive && !isRevealed {
            HStack {
                Text("••••••••").font(.title2.monospaced())
                Spacer()
                eyeButton
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                if item.isSensitive {
                    HStack {
                        Spacer(); eyeButton
                    }
                }
                body(for: item.kind)
            }
        }
    }

    private var eyeButton: some View {
        Button(action: onToggleReveal) {
            Image(systemName: isRevealed ? "eye.slash" : "eye")
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.borderless)
        .help(isRevealed ? Text("Hide") : Text("Show"))
        .accessibilityLabel(isRevealed ? Text("Hide") : Text("Show"))
    }

    @ViewBuilder private func body(for kind: ClipKind) -> some View {
        switch kind {
        case .text:
            Text(SearchHighlighter.preview(item.previewText, query: query))
                .font(looksLikeCode ? .system(size: 11, design: .monospaced) : .system(size: 12))
                .lineLimit(6)
        case .richText:
            if isSearching {
                // While searching, show the matching part as plain text so the match is visible.
                Text(SearchHighlighter.preview(item.previewText, query: query))
                    .font(.system(size: 12))
                    .lineLimit(6)
            } else {
                RichTextPreview(item: item, store: store, model: model)
            }
        case .image:
            if let data = item.thumbnail, let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: "photo").font(.largeTitle).foregroundStyle(.secondary)
            }
        case .file:
            FilePreview(paths: item.previewText.split(separator: "\n").map(String.init), query: query)
        case .link:
            VStack(alignment: .leading, spacing: 4) {
                Text(
                    SearchHighlighter.highlighted(
                        URL(string: item.previewText.trimmingCharacters(in: .whitespacesAndNewlines))?.host() ?? "",
                        query: query
                    )
                )
                .font(.headline)
                .lineLimit(1)
                Text(SearchHighlighter.preview(item.previewText, query: query))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
            }
        case .color:
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(hex: item.previewText) ?? .clear)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.15)))
                Text(SearchHighlighter.highlighted(item.previewText, query: query))
                    .font(.system(.body, design: .monospaced))
            }
        }
    }

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var looksLikeCode: Bool {
        let text = item.previewText
        return text.contains("{") || text.contains(";\n") || text.contains("    ") || text.contains("\t")
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 6) {
            if item.isSensitive, let expiry = item.expiresAt {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Label(
                        SensitiveLifecycle.countdown(
                            until: expiry,
                            now: context.date,
                            secondsSuffix: String(localized: "s", comment: "Seconds suffix in a countdown, e.g. 45s")
                        ),
                        systemImage: "timer"
                    )
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.red)
                }
                .accessibilityHidden(true)
            } else {
                Text(footerText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.caption2.monospacedDigit())
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
            }
        }
    }

    private var footerText: String {
        switch item.kind {
        case .text, .richText, .link:
            return String(localized: "\(item.previewText.count) characters")
        case .image:
            return item.previewText
        case .file, .color:
            return ByteCountFormatter.string(fromByteCount: Int64(item.byteSize), countStyle: .file)
        }
    }

    private var accessibilityText: Text {
        let app = item.sourceBundleID.flatMap(AppIconCache.name(for:)) ?? ""
        let time = RelativeTime.string(for: item.lastCopiedAt, now: Date())
        if item.isSensitive, let expiry = item.expiresAt {
            let minutes = max(1, Int(expiry.timeIntervalSinceNow / 60))
            return Text("Sensitive item, expires in \(minutes) minutes")
        }
        return Text("\(item.kind.title), \(app), \(time), \(String(item.previewText.prefix(120)))")
    }
}

private struct RichTextPreview: View {
    let item: ClipSummary
    let store: ItemStore?
    let model: AppModel
    @State private var attributed: AttributedString?

    var body: some View {
        Group {
            if let attributed {
                Text(attributed).lineLimit(7)
            } else {
                Text(item.previewText).font(.system(size: 12)).lineLimit(6)
            }
        }
        .task(id: item.id) {
            guard let store else { return }
            attributed = await model.richPreview(for: item.id, store: store)
        }
    }
}

private struct FilePreview: View {
    let paths: [String]
    let query: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let first = paths.first {
                Image(nsImage: NSWorkspace.shared.icon(forFile: first))
                    .resizable()
                    .frame(width: 64, height: 64)
                Text(SearchHighlighter.highlighted((first as NSString).lastPathComponent, query: query))
                    .font(.callout.weight(.medium))
                    .lineLimit(2)
                if paths.count > 1 {
                    Text("+\(paths.count - 1)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

extension ClipKind {
    var title: String {
        switch self {
        case .text: String(localized: "Text")
        case .richText: String(localized: "Rich text")
        case .image: String(localized: "Image")
        case .file: String(localized: "File")
        case .link: String(localized: "Link")
        case .color: String(localized: "Color")
        }
    }
}

/// Source app icons and names, looked up once per bundle ID.
@MainActor
enum AppIconCache {
    private static var icons: [String: NSImage] = [:]

    static func icon(for bundleID: String?) -> NSImage? {
        guard let bundleID else { return nil }
        if let cached = icons[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons[bundleID] = icon
        return icon
    }

    static func name(for bundleID: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }
}

enum RelativeTime {
    static func string(for date: Date, now: Date) -> String {
        if now.timeIntervalSince(date) < 60 { return String(localized: "now") }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

extension Color {
    /// `#RRGGBB` or `#RRGGBBAA`.
    init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.hasPrefix("#") else { return nil }
        value.removeFirst()
        guard value.count == 6 || value.count == 8, let number = UInt64(value, radix: 16) else { return nil }
        let hasAlpha = value.count == 8
        let red = Double((number >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let green = Double((number >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let blue = Double((number >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let alpha = hasAlpha ? Double(number & 0xFF) / 255 : 1
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
