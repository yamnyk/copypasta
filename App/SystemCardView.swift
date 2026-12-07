import AppKit
import CopypastaCore
import SwiftUI

/// One history card in the System style: the look from before the sticker restyle. Square,
/// 220 pt (180 pt in compact mode), system fonts and colours, follows light and dark mode.
struct SystemCardView: View {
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
    private var shape: CardShape { CardShape(radius: 14, fold: item.isPinned ? 18 : 0) }
    /// A faint warm wash for pinned cards.
    static let warm = Color(red: 0.98, green: 0.80, blue: 0.40)
    private var side: CGFloat { StickerMetrics.cardSide(compact: isCompact) }
    private var lineLimit: Int { isCompact ? 4 : 6 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            footer
        }
        .padding(12)
        .frame(width: side, height: side)
        .background {
            ZStack {
                shape.fill(.background)
                if item.isPinned { shape.fill(Self.warm.opacity(0.16)) }
            }
        }
        .overlay {
            let width: CGFloat = isSelected ? 3 : 1
            shape.stroke(borderColor, lineWidth: width).padding(width / 2)
        }
        .overlay(alignment: .topLeading) {
            if item.isPinned {
                PinFold(size: 18, fill: Self.warm.opacity(0.85), stroke: .primary.opacity(0.35), lineWidth: 1)
            }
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
            PinButton(isPinned: item.isPinned, tint: .secondary, action: onTogglePin)
                .opacity(isHovered ? 1 : 0)
                .allowsHitTesting(isHovered)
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
                .lineLimit(lineLimit)
        case .richText:
            if isSearching {
                // While searching, show the matching part as plain text so the match is visible.
                Text(SearchHighlighter.preview(item.previewText, query: query))
                    .font(.system(size: 12))
                    .lineLimit(lineLimit)
            } else {
                RichTextPreview(item: item, store: store, model: model, lineLimit: lineLimit)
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
