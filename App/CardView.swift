import AppKit
import CopypastaCore
import SwiftUI

/// One history card in the landing page's sticker style: paper card, ink border, white ring,
/// ⌘N badge, kind label and info on top, source app and time below. Sensitive cards are ink
/// with a red ring and a red star.
struct CardView: View {
    let item: ClipSummary
    let index: Int
    /// The current search; matches are marked yellow.
    let query: String
    let isSelected: Bool
    let isRevealed: Bool
    let isCompact: Bool
    let store: ItemStore?
    let model: AppModel
    let onToggleReveal: () -> Void
    var onTogglePin: () -> Void = {}

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    private var side: CGFloat { StickerMetrics.cardSide(compact: isCompact) }
    private var fold: CGFloat { item.isPinned ? StickerMetrics.fold : 0 }
    private var shape: CardShape { CardShape(radius: StickerMetrics.radius, fold: fold) }
    /// Sensitive cards stay ink; pinned ones are warm paper.
    private var fill: Color {
        if item.isSensitive { return Sticker.ink }
        return item.isPinned ? Sticker.paperWarm : Sticker.paper
    }
    private var ink: Color { item.isSensitive ? Sticker.paper : Sticker.ink }
    /// Secondary text: dimmed, or full strength with Increase Contrast.
    private var dim: Color { contrast == .increased ? ink : ink.opacity(0.65) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            footer
        }
        .padding(14)
        .frame(width: side, height: side)
        .foregroundStyle(ink)
        .background(fill, in: shape)
        .overlay { shape.stroke(Sticker.ink, lineWidth: StickerMetrics.border).padding(StickerMetrics.border / 2) }
        .overlay(alignment: .topLeading) {
            if item.isPinned { PinFold(size: fold, fill: Sticker.fold, stroke: Sticker.ink, lineWidth: 2.5) }
        }
        .padding(StickerMetrics.ring)
        .background(
            ringColor,
            in: CardShape(
                radius: StickerMetrics.radius + StickerMetrics.ring,
                fold: item.isPinned ? fold + StickerMetrics.ring * 0.8 : 0)
        )
        .padding(StickerMetrics.selectionGap + StickerMetrics.selectionWidth)
        .overlay { selectionOutline }
        // Drawn last so its solid fill always covers the selection and hover outlines.
        .overlay(alignment: .topTrailing) {
            if index < 9 {
                let inset = StickerMetrics.selectionGap + StickerMetrics.selectionWidth
                StickerBadge(text: "⌘\(index + 1)")
                    .offset(x: 10 - inset, y: inset - StickerMetrics.badgeOverhang)
            }
        }
        .stickerTilt(index: index, isSelected: isSelected, reduceMotion: reduceMotion)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isSelected)
        .onHover { isHovered = $0 }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The white sticker ring; red on sensitive cards.
    private var ringColor: Color { item.isSensitive ? Sticker.red : Sticker.white }

    @ViewBuilder private var selectionOutline: some View {
        let radius =
            StickerMetrics.radius + StickerMetrics.ring + StickerMetrics.selectionGap + StickerMetrics.selectionWidth
        if isSelected {
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(Sticker.acid, lineWidth: StickerMetrics.selectionWidth)
        } else if isHovered {
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(Sticker.acid.opacity(0.4), lineWidth: 2)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.kind.title.uppercased())
                    .font(Sticker.display(12))
                    .foregroundStyle(dim)
                    .lineLimit(1)
                if !item.isSensitive {
                    Text(infoText)
                        .font(Sticker.mono(10, weight: .semibold))
                        .foregroundStyle(dim)
                        .lineLimit(1)
                }
            }
            // Clear of the folded corner.
            .padding(.leading, item.isPinned ? StickerMetrics.fold - 8 : 0)
            Spacer(minLength: 0)
            PinButton(isPinned: item.isPinned, tint: ink, action: onTogglePin)
                .opacity(isHovered ? 1 : 0)
                .allowsHitTesting(isHovered)
            if item.isSensitive {
                VStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Sticker.red)
                        .accessibilityHidden(true)
                    eyeButton
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if item.isSensitive && !isRevealed {
            Text(verbatim: "••••••••")
                .font(Sticker.mono(22, weight: .bold))
                .tracking(4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            body(for: item.kind)
        }
    }

    private var eyeButton: some View {
        Button(action: onToggleReveal) {
            Image(systemName: isRevealed ? "eye.slash" : "eye")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Sticker.paper)
                .frame(width: 26, height: 22)
        }
        .buttonStyle(.borderless)
        .help(isRevealed ? Text("Hide") : Text("Show"))
        .accessibilityLabel(isRevealed ? Text("Hide") : Text("Show"))
    }

    private var lineLimit: Int { isCompact ? 4 : 6 }

    @ViewBuilder private func body(for kind: ClipKind) -> some View {
        switch kind {
        case .text:
            Text(SearchHighlighter.preview(item.previewText, query: query))
                .font(Sticker.mono(looksLikeCode ? 12 : 13))
                .lineLimit(lineLimit)
        case .richText:
            if isSearching {
                // While searching, show the matching part as plain text so the match is visible.
                Text(SearchHighlighter.preview(item.previewText, query: query))
                    .font(Sticker.mono(13))
                    .lineLimit(lineLimit)
            } else {
                RichTextPreview(item: item, store: store, model: model, lineLimit: lineLimit)
            }
        case .image:
            if let data = item.thumbnail, let image = NSImage(data: data) {
                // Fit, not fill: a wide screenshot must stay inside the card. The frame hugs the image.
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(inkFrame)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: "photo").font(.largeTitle).foregroundStyle(dim)
            }
        case .file:
            FilePreview(paths: item.previewText.split(separator: "\n").map(String.init), query: query)
        case .link:
            Text(SearchHighlighter.preview(linkText, query: query))
                .font(Sticker.mono(13))
                .lineLimit(lineLimit)
        case .color:
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: item.previewText) ?? .clear)
                    .overlay(inkFrame)
                Text(SearchHighlighter.highlighted(item.previewText.uppercased(), query: query))
                    .font(Sticker.mono(13, weight: .bold))
            }
        }
    }

    private var inkFrame: some View {
        RoundedRectangle(cornerRadius: 8).strokeBorder(Sticker.ink, lineWidth: StickerMetrics.border)
    }

    /// The link without its scheme, like the landing page shows it.
    private var linkText: String {
        let text = item.previewText.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["https://", "http://"] where text.lowercased().hasPrefix(prefix) {
            return String(text.dropFirst(prefix.count))
        }
        return text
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
            if let icon = AppIconCache.icon(for: item.sourceBundleID) {
                Image(nsImage: icon).resizable().frame(width: 14, height: 14).accessibilityHidden(true)
            }
            if let bundleID = item.sourceBundleID, let name = AppIconCache.name(for: bundleID) {
                Text(verbatim: name)
                    .font(Sticker.mono(12, weight: .bold))
                    .foregroundStyle(dim)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 4)
            if item.isSensitive, let expiry = item.expiresAt {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(
                        verbatim: SensitiveLifecycle.countdown(
                            until: expiry,
                            now: context.date,
                            secondsSuffix: String(localized: "s", comment: "Seconds suffix in a countdown, e.g. 45s")
                        )
                    )
                    .font(Sticker.mono(13, weight: .bold))
                    .foregroundStyle(Sticker.acid)
                    .monospacedDigit()
                }
                .accessibilityHidden(true)
            } else {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(RelativeTime.string(for: item.lastCopiedAt, now: context.date))
                        .font(Sticker.mono(12, weight: .bold))
                        .foregroundStyle(dim)
                        .lineLimit(1)
                }
            }
        }
    }

    /// Size details shown next to the kind label: characters, image size or byte count.
    private var infoText: String {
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
        return Text("\(item.kind.title), \(infoText), \(app), \(time), \(String(item.previewText.prefix(120)))")
    }
}

struct RichTextPreview: View {
    let item: ClipSummary
    let store: ItemStore?
    let model: AppModel
    let lineLimit: Int
    @State private var attributed: AttributedString?

    var body: some View {
        Group {
            if let attributed {
                Text(attributed).lineLimit(lineLimit + 1)
            } else {
                Text(item.previewText).font(Sticker.mono(13)).lineLimit(lineLimit)
            }
        }
        .task(id: item.id) {
            guard let store else { return }
            attributed = await model.richPreview(for: item.id, store: store)
        }
    }
}

struct FilePreview: View {
    let paths: [String]
    let query: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let first = paths.first {
                Image(nsImage: NSWorkspace.shared.icon(forFile: first))
                    .resizable()
                    .frame(width: 64, height: 64)
                Text(SearchHighlighter.highlighted((first as NSString).lastPathComponent, query: query))
                    .font(Sticker.mono(13, weight: .bold))
                    .lineLimit(2)
                if paths.count > 1 {
                    Text("+\(paths.count - 1)")
                        .font(Sticker.mono(12, weight: .bold))
                        .opacity(0.65)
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
