import AppKit
import CoreText
import SwiftUI

/// The picker's "sticker" style guide, taken from the landing page (`docs/index.html`).
enum Sticker {
    static let ink = Color(red: 0x0D / 255, green: 0x0D / 255, blue: 0x0D / 255)
    static let paper = Color(red: 0xF7 / 255, green: 0xF2 / 255, blue: 0xE8 / 255)
    static let white = Color.white
    static let red = Color(red: 1, green: 0x1F / 255, blue: 0x1F / 255)
    static let acid = Color(red: 0xE4 / 255, green: 1, blue: 0x1A / 255)
    static let muted = Color(red: 0xB9 / 255, green: 0xB4 / 255, blue: 0xAA / 255)
    static let field = Color(red: 0x1F / 255, green: 0x1F / 255, blue: 0x1F / 255)

    static let displayFontName = "Unbounded-Bold"

    static func display(_ size: CGFloat) -> Font { .custom(displayFontName, size: size) }
    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// Registers the bundled Unbounded font for this process. Safe to call more than once.
    static func registerFonts(bundle: Bundle = .main) {
        guard NSFont(name: displayFontName, size: 12) == nil,
            let url = bundle.url(forResource: displayFontName, withExtension: "ttf")
        else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

/// Sizes of the sticker layout. The strip's minimum heights are derived from them.
enum StickerMetrics {
    static let cardSide: CGFloat = 220
    static let compactCardSide: CGFloat = 180
    static let border: CGFloat = 3
    static let ring: CGFloat = 4
    static let radius: CGFloat = 16
    static let selectionWidth: CGFloat = 5
    static let selectionGap: CGFloat = 6
    static let lift: CGFloat = 8
    static let badgeOverhang: CGFloat = 12
    static let topLine: CGFloat = 6
    static let resizeHandle: CGFloat = 14
    static let topBar: CGFloat = 52
    static let hintBar: CGFloat = 44
    /// The folded corner of a pinned card.
    static let fold: CGFloat = 22

    static func cardSide(compact: Bool) -> CGFloat { compact ? compactCardSide : cardSide }

    /// A card's full footprint: the card plus its ring, selection gap and selection outline.
    static func cardOuterSide(compact: Bool) -> CGFloat {
        cardSide(compact: compact) + 2 * (ring + selectionGap + selectionWidth)
    }

    /// Space above and below the cards row for the selected card's lift, the ⌘N badge
    /// (it overhangs the ring by more than the selection outline) and the tilt.
    static var cardVerticalPadding: CGFloat {
        lift + max(badgeOverhang - (selectionGap + selectionWidth), 0) + 5
    }

    static var chrome: CGFloat { topLine + resizeHandle + topBar + cardVerticalPadding * 2 }

    static var normalMinHeight: Double { Double((chrome + cardOuterSide(compact: false) + hintBar).rounded(.up)) }
    static var compactMinHeight: Double { Double((chrome + cardOuterSide(compact: true)).rounded(.up)) }

    /// Tilt by position, like the landing page: odd cards lean left, even ones right.
    static func tilt(index: Int) -> Angle { .degrees(index.isMultiple(of: 2) ? -1.2 : 1) }
}

/// Sizes of the System style (the look from before the sticker restyle), for its minimum heights.
enum SystemMetrics {
    static let resizeHandle: CGFloat = 14
    static let topBar: CGFloat = 38
    static let cardsTopPadding: CGFloat = 8
    static let cardsBottomPadding: CGFloat = 16
    static let hintBar: CGFloat = 36

    static var chrome: CGFloat { resizeHandle + topBar + cardsTopPadding + cardsBottomPadding }
    static var normalMinHeight: Double { Double(chrome + StickerMetrics.cardSide + hintBar) }
    static var compactMinHeight: Double { Double(chrome + StickerMetrics.compactCardSide) }
}

extension EnvironmentValues {
    /// The picker style, for shared pieces like keycaps and the hint bar.
    @Entry var pickerStyle: AppSettings.PickerStyle = .sticker
}

/// A keyboard key: the landing page's `kbd` in the sticker style, a small system badge (the
/// old ⌘N badge look) in the System style.
struct KeycapView: View {
    let label: String
    var minWidth: CGFloat = 26
    @Environment(\.pickerStyle) private var style

    var body: some View {
        if style == .sticker {
            sticker
        } else {
            Text(verbatim: label)
                .font(.caption.monospaced().weight(.semibold))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .frame(minWidth: 20)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                .accessibilityHidden(true)
        }
    }

    private var sticker: some View {
        Text(verbatim: label)
            .font(Sticker.mono(12, weight: .bold))
            .foregroundStyle(Sticker.ink)
            .padding(.horizontal, 6)
            .frame(minWidth: minWidth, minHeight: 24)
            .background(Sticker.paper, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Sticker.ink, lineWidth: 2))
            .padding(2)
            .background(Sticker.white, in: RoundedRectangle(cornerRadius: 9))
            .accessibilityHidden(true)
    }
}

/// The ⌘N badge that overhangs a card's top-right corner.
struct StickerBadge: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(Sticker.mono(12, weight: .bold))
            .foregroundStyle(Sticker.paper)
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(Sticker.ink, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Sticker.white, lineWidth: 2))
    }
}

/// A keycap-looking icon button for the picker's top bar.
struct StickerButtonStyle: ButtonStyle {
    var isOn = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Sticker.ink)
            .frame(width: 28, height: 24)
            .background(isOn ? Sticker.acid : Sticker.paper, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Sticker.ink, lineWidth: 2))
            .padding(2)
            .background(Sticker.white, in: RoundedRectangle(cornerRadius: 9))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension View {
    /// Leans the card by position and lifts the selected one. Reduce Motion turns both off.
    func stickerTilt(index: Int, isSelected: Bool, reduceMotion: Bool) -> some View {
        let tilted = !reduceMotion && !isSelected
        return
            self
            .rotationEffect(tilted ? StickerMetrics.tilt(index: index) : .zero)
            .offset(y: isSelected && !reduceMotion ? -StickerMetrics.lift : 0)
    }
}
