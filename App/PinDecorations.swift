import CopypastaCore
import SwiftUI

extension Sticker {
    /// Warm paper for pinned cards.
    static let paperWarm = Color(red: 0xFB / 255, green: 0xE6 / 255, blue: 0xB4 / 255)
    /// The underside of a pinned card's folded corner.
    static let fold = Color(red: 0xE0 / 255, green: 0xBE / 255, blue: 0x72 / 255)
}

/// The triangle of a folded (dog-eared) top-leading corner: from the top edge to the left edge.
struct FoldTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The part of the card the fold hides: the corner itself, cut away so the strip shows through.
struct FoldCut: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// A card's shape with its top-leading corner folded away when pinned.
struct CardShape: Shape {
    let radius: CGFloat
    let fold: CGFloat

    func path(in rect: CGRect) -> Path {
        guard fold > 0 else { return RoundedRectangle(cornerRadius: radius).path(in: rect) }
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + fold, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY),
            radius: radius)
        path.addArc(
            tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY),
            radius: radius)
        path.addArc(
            tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY),
            radius: radius)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + fold))
        path.closeSubpath()
        return path
    }
}

/// The folded flap drawn over a pinned card's top-leading corner.
struct PinFold: View {
    let size: CGFloat
    let fill: Color
    let stroke: Color
    var lineWidth: CGFloat = 2

    var body: some View {
        ZStack {
            FoldTriangle().fill(fill)
            FoldTriangle().stroke(stroke, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.25), radius: 1.5, x: 1, y: 1.5)
        .accessibilityHidden(true)
    }
}

/// The thin line between the pinned cards and the rest of the history. A soft shadow gives it
/// depth; Reduce Transparency and Increase Contrast get a plain solid line.
struct PinGroupDivider: View {
    let height: CGFloat
    @Environment(\.pickerStyle) private var style
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var plain: Bool { reduceTransparency || contrast == .increased }

    var body: some View {
        let color: Color = style == .sticker ? Sticker.paper.opacity(plain ? 1 : 0.55) : Color.primary.opacity(0.25)
        Capsule()
            .fill(color)
            .frame(width: 2, height: height)
            .shadow(color: .black.opacity(plain ? 0 : 0.45), radius: 4, x: 2, y: 0)
            .accessibilityHidden(true)
    }
}

/// The hover button that pins or unpins a card.
struct PinButton: View {
    let isPinned: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isPinned ? "pin.slash.fill" : "pin.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(isPinned ? Text("Unpin") : Text("Pin"))
        .accessibilityLabel(isPinned ? Text("Unpin") : Text("Pin"))
    }
}

/// The editor shown over the cards while one is edited. It is drawn inside the strip itself, so
/// the strip keeps the keyboard and copypasta never activates: the previous app stays frontmost.
struct EditOverlay: View {
    let item: ClipSummary
    @Bindable var state: PickerState
    let onSave: () -> Void
    let onCancel: () -> Void

    @Environment(\.pickerStyle) private var style
    @FocusState private var focused: Bool

    private var isSticker: Bool { style == .sticker }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(verbatim: isSticker ? item.kind.title.uppercased() : item.kind.title)
                    .font(isSticker ? Sticker.display(12) : .caption.weight(.semibold))
                Text("Editing")
                    .font(isSticker ? Sticker.mono(11, weight: .bold) : .caption)
                    .opacity(0.65)
                Spacer()
            }
            TextEditor(text: $state.editText)
                .font(isSticker ? Sticker.mono(13, weight: .medium) : .system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(editorBackground, in: RoundedRectangle(cornerRadius: 8))
                .focused($focused)
                .onChange(of: state.editText) { state.editError = nil }
                .accessibilityLabel(Text("Edited text"))
            HStack(spacing: 8) {
                if let error = state.editError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(isSticker ? Sticker.mono(11, weight: .bold) : .caption)
                        .foregroundStyle(isSticker ? Sticker.red : .red)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Button(action: onCancel) {
                    HStack(spacing: 4) {
                        Text("Cancel")
                        KeycapView(label: "esc")
                    }
                }
                Button(action: onSave) {
                    HStack(spacing: 4) {
                        Text("Save")
                        KeycapView(label: "⌘↩")
                    }
                }
                .disabled(state.editError != nil)
            }
            .buttonStyle(.borderless)
            .font(isSticker ? Sticker.mono(12, weight: .bold) : .callout)
        }
        .padding(14)
        .foregroundStyle(isSticker ? Sticker.ink : Color.primary)
        .modifier(EditFrame(isSticker: isSticker, isPinned: item.isPinned))
        .frame(maxWidth: 520)
        .onAppear { focused = true }
    }

    private var editorBackground: Color {
        isSticker ? Sticker.white.opacity(0.7) : Color.primary.opacity(0.06)
    }
}

/// The edit overlay's frame: a sticker with a dashed ink border, or a system card with an accent border.
private struct EditFrame: ViewModifier {
    let isSticker: Bool
    let isPinned: Bool

    func body(content: Content) -> some View {
        if isSticker {
            let shape = RoundedRectangle(cornerRadius: StickerMetrics.radius)
            content
                .background(isPinned ? Sticker.paperWarm : Sticker.paper, in: shape)
                .overlay {
                    shape.strokeBorder(Sticker.ink, style: StrokeStyle(lineWidth: StickerMetrics.border, dash: [7, 4]))
                }
                .padding(StickerMetrics.ring)
                .background(
                    Sticker.white, in: RoundedRectangle(cornerRadius: StickerMetrics.radius + StickerMetrics.ring))
        } else {
            let shape = RoundedRectangle(cornerRadius: 14)
            content
                .background(.background, in: shape)
                .overlay { shape.strokeBorder(Color.accentColor, lineWidth: 2) }
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        }
    }
}
