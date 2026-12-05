import CopypastaCore
import KeyboardShortcuts
import SwiftUI

/// The strip: a white top line, a top bar with the hotkey and search, the cards (newest first)
/// and, outside compact mode, a bar of key hints. Styled after the landing page.
struct PickerView: View {
    let model: AppModel
    @Bindable var state: PickerState
    let onPaste: (ClipSummary, Bool) -> Void
    let onResize: (CGFloat) -> Void
    let onToggleCompact: () -> Void
    let onOpenSettings: () -> Void

    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let items = state.filtered(model.items)
        VStack(spacing: 0) {
            Rectangle()
                .fill(Sticker.white)
                .frame(height: StickerMetrics.topLine)
            ResizeHandle(onResize: onResize)
            topBar(count: items.count)
            if items.isEmpty {
                emptyState
            } else {
                cards(items)
            }
            if !state.isCompact {
                HintBar()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { stripBackground }
        .environment(\.colorScheme, .dark)
        .onAppear { searchFocused = true }
        .onChange(of: state.query) { state.selectedIndex = 0 }
    }

    /// Black at the chosen tint over a blur: Liquid Glass on macOS 26+, a material before that.
    /// Reduce Transparency gives solid black.
    @ViewBuilder private var stripBackground: some View {
        let tint = model.settings.backgroundTint
        if reduceTransparency {
            Color.black
        } else if #available(macOS 26, *) {
            Color.clear.glassEffect(.regular.tint(.black.opacity(tint)), in: .rect(cornerRadius: 0))
        } else {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Color.black.opacity(tint)
            }
        }
    }

    private func topBar(count: Int) -> some View {
        HStack(spacing: 10) {
            HotkeyCaps()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(Sticker.muted)
                TextField("Search…", text: $state.query)
                    .textFieldStyle(.plain)
                    .font(Sticker.mono(14, weight: .bold))
                    .foregroundStyle(Sticker.paper)
                    .focused($searchFocused)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: 360, minHeight: 34)
            .background(Sticker.field, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.18), lineWidth: 2))

            if model.settings.isPaused {
                Label("Capture paused", systemImage: "pause.circle.fill")
                    .font(Sticker.mono(12, weight: .bold))
                    .foregroundStyle(Sticker.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Sticker.acid, in: RoundedRectangle(cornerRadius: 7))
            }
            Spacer()
            controls(count: count)
        }
        .padding(.horizontal, 20)
        .frame(height: StickerMetrics.topBar)
    }

    /// Item count, compact toggle, pause and settings, right side of the top bar.
    @ViewBuilder private func controls(count: Int) -> some View {
        Text("\(count) items")
            .font(Sticker.mono(12, weight: .bold))
            .foregroundStyle(Sticker.paper)
            .monospacedDigit()
        Button(action: onToggleCompact) {
            Image(
                systemName: state.isCompact
                    ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left")
        }
        .buttonStyle(StickerButtonStyle(isOn: state.isCompact))
        .help(state.isCompact ? Text("Compact mode (⌘= to turn off)") : Text("Compact mode (⌘−)"))
        .accessibilityLabel(Text("Compact mode"))
        .accessibilityValue(state.isCompact ? Text("On") : Text("Off"))
        Button {
            model.settings.isPaused ? model.resume() : model.pause(minutes: nil)
        } label: {
            Image(systemName: model.settings.isPaused ? "play.fill" : "pause.fill")
        }
        .buttonStyle(StickerButtonStyle())
        .help(model.settings.isPaused ? Text("Resume capture") : Text("Pause capture"))
        Button(action: onOpenSettings) {
            Image(systemName: "gearshape.fill")
        }
        .buttonStyle(StickerButtonStyle())
        .help(Text("Settings"))
    }

    private func cards(_ items: [ClipSummary]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 22) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        CardView(
                            item: item,
                            index: index,
                            query: state.query,
                            isSelected: index == state.selectedIndex,
                            isRevealed: state.revealed.contains(item.id),
                            isCompact: state.isCompact,
                            store: model.storeForPreviews,
                            model: model,
                            onToggleReveal: { toggleReveal(item.id) }
                        )
                        .id(item.id)
                        .onTapGesture { onPaste(item, false) }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, StickerMetrics.cardVerticalPadding)
            }
            .frame(maxHeight: .infinity)
            .onChange(of: state.selectedIndex) { _, newValue in
                guard items.indices.contains(newValue) else { return }
                withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(items[newValue].id, anchor: .center) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            if state.query.isEmpty {
                Text("Copy something — it will appear here")
            } else {
                Text("Nothing matches “\(state.query)” · Esc to clear")
            }
        }
        .font(Sticker.mono(14, weight: .bold))
        .foregroundStyle(Sticker.paper)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func toggleReveal(_ id: UUID) {
        if state.revealed.contains(id) {
            state.revealed.remove(id)
        } else {
            state.revealed.insert(id)
        }
    }
}

/// The picker hotkey as keycaps, e.g. ⌃ ⌘ V. Follows the shortcut set in Settings.
private struct HotkeyCaps: View {
    var body: some View {
        let parts = Self.parts(of: KeyboardShortcuts.getShortcut(for: .togglePicker))
        HStack(spacing: 6) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                KeycapView(label: part)
            }
        }
    }

    /// Splits a shortcut into modifier glyphs and the key.
    static func parts(of shortcut: KeyboardShortcuts.Shortcut?) -> [String] {
        guard let shortcut else { return [] }
        let modifierGlyphs: Set<Character> = ["⌃", "⌥", "⇧", "⌘", "🌐"]
        let text = shortcut.description
        let modifiers = text.prefix { modifierGlyphs.contains($0) }.map(String.init)
        let key = String(text.dropFirst(modifiers.count))
        return key.isEmpty ? modifiers : modifiers + [key]
    }
}

/// Key hints along the bottom of the strip.
private struct HintBar: View {
    var body: some View {
        HStack(spacing: 22) {
            hint(["←", "→"], Text("move"))
            hint(["↩"], Text("paste"))
            hint(["⇧", "↩"], Text("plain text"))
            hint(["⌘", "1–9"], Text("jump to card"))
            hint(["⌘", "⌫"], Text("delete"))
            hint(["⌘", "−"], Text("compact"))
            hint(["esc"], Text("close"))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .frame(height: StickerMetrics.hintBar)
    }

    private func hint(_ keys: [String], _ label: Text) -> some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { KeycapView(label: $0) }
            label
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Sticker.paper)
                .padding(.leading, 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Thin area along the top edge; dragging it changes the strip height (remembered per mode).
private struct ResizeHandle: View {
    let onResize: (CGFloat) -> Void
    @State private var lastY: CGFloat = 0

    var body: some View {
        Capsule()
            .fill(Sticker.paper.opacity(0.6))
            .frame(width: 44, height: 4)
            .frame(maxWidth: .infinity)
            .frame(height: StickerMetrics.resizeHandle)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .onChanged { value in
                        // Dragging up (negative translation) makes the strip taller.
                        let delta = -(value.translation.height - lastY)
                        lastY = value.translation.height
                        onResize(delta)
                    }
                    .onEnded { _ in lastY = 0 }
            )
            .accessibilityLabel(Text("Resize strip"))
    }
}
