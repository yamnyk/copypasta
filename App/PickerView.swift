import CopypastaCore
import KeyboardShortcuts
import SwiftUI

/// The strip: a top bar with the hotkey and search, the cards (newest first) and, outside
/// compact mode, a bar of key hints. Drawn in the sticker style (after the landing page, with a
/// white top line, always dark) or the System style (the look from before it, follows light and
/// dark mode), per Settings > Appearance > Style.
struct PickerView: View {
    let model: AppModel
    @Bindable var state: PickerState
    let onPaste: (ClipSummary, Bool) -> Void
    let onResize: (CGFloat) -> Void
    let onToggleCompact: () -> Void
    let onOpenSettings: () -> Void
    let onToggleLock: () -> Void
    let onClose: () -> Void
    let onTogglePin: (ClipSummary) -> Void
    let onEdit: (ClipSummary) -> Void
    let onDelete: (ClipSummary) -> Void
    let onSaveEdit: () -> Void
    let onCancelEdit: () -> Void

    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var systemScheme

    private var style: AppSettings.PickerStyle { model.settings.pickerStyle }
    private var isSticker: Bool { style == .sticker }

    var body: some View {
        let items = state.filtered(model.items)
        VStack(spacing: 0) {
            if isSticker {
                Rectangle()
                    .fill(Sticker.white)
                    .frame(height: StickerMetrics.topLine)
            }
            ResizeHandle(onResize: onResize)
            if isSticker {
                topBar(count: items.count)
            } else {
                systemTopBar(count: items.count)
            }
            if items.isEmpty {
                emptyState
            } else {
                cards(items)
                    .overlay { editOverlay }
            }
            if !state.isCompact {
                HintBar(bindings: state.bindings)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if isSticker { stripBackground } else { systemBackground }
        }
        .environment(\.colorScheme, isSticker ? .dark : systemScheme)
        .environment(\.pickerStyle, style)
        // While Settings is open the strip is only a preview.
        .allowsHitTesting(!state.isPreview)
        .onAppear { searchFocused = !state.isPreview && state.isSearchFocused }
        .onChange(of: state.isPreview) { _, preview in searchFocused = !preview && state.isSearchFocused }
        // Esc moves focus from search to the cards; typing moves it back (see PickerController).
        .onChange(of: state.isSearchFocused) { _, focused in searchFocused = focused && !state.isPreview }
        .onChange(of: searchFocused) { _, focused in
            if !state.isPreview { state.isSearchFocused = focused }
        }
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

    /// System style: glass or material as before the sticker restyle, with the window colour laid
    /// over it at the chosen tint (0% is pure glass). Reduce Transparency gives the window colour.
    @ViewBuilder private var systemBackground: some View {
        let window = Color(nsColor: .windowBackgroundColor)
        if reduceTransparency {
            window
        } else if #available(macOS 26, *) {
            ZStack {
                Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 0))
                window.opacity(model.settings.backgroundTint)
            }
        } else {
            ZStack {
                Rectangle().fill(.regularMaterial)
                window.opacity(model.settings.backgroundTint)
            }
        }
    }

    /// System style top bar: the bar from before the sticker restyle, plus the hotkey caps and the
    /// compact toggle.
    private func systemTopBar(count: Int) -> some View {
        HStack(spacing: 12) {
            HotkeyCaps()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search…", text: $state.query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .frame(maxWidth: 320)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))

            if model.settings.isPaused {
                Label("Capture paused", systemImage: "pause.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Spacer()
            Text("\(count) items")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            lockButton.buttonStyle(.borderless)
            compactButton.buttonStyle(.borderless)
            Button {
                model.settings.isPaused ? model.resume() : model.pause(minutes: nil)
            } label: {
                Image(systemName: model.settings.isPaused ? "play.fill" : "pause.fill")
            }
            .buttonStyle(.borderless)
            .help(model.settings.isPaused ? Text("Resume capture") : Text("Pause capture"))
            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help(Text("Settings"))
            closeButton.buttonStyle(.borderless)
        }
        .padding(.horizontal, 16)
        .frame(height: SystemMetrics.topBar)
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

    /// Item count, lock, compact toggle, pause, settings and close, right side of the top bar.
    @ViewBuilder private func controls(count: Int) -> some View {
        Text("\(count) items")
            .font(Sticker.mono(12, weight: .bold))
            .foregroundStyle(Sticker.paper)
            .monospacedDigit()
        lockButton.buttonStyle(StickerButtonStyle(isOn: state.isLocked))
        compactButton.buttonStyle(StickerButtonStyle(isOn: state.isCompact))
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
        closeButton.buttonStyle(StickerButtonStyle())
    }

    private func cards(_ items: [ClipSummary]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: isSticker ? 22 : 14) {
                    let firstUnpinned = items.firstIndex { !$0.isPinned }
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0, index == firstUnpinned {
                            PinGroupDivider(height: StickerMetrics.cardSide(compact: state.isCompact) * 0.8)
                        }
                        card(item, index: index)
                            .id(item.id)
                            .onTapGesture { onPaste(item, false) }
                            .contextMenu { cardMenu(item) }
                    }
                }
                .padding(.horizontal, isSticker ? 24 : 16)
                .padding(.top, isSticker ? StickerMetrics.cardVerticalPadding : SystemMetrics.cardsTopPadding)
                .padding(.bottom, isSticker ? StickerMetrics.cardVerticalPadding : SystemMetrics.cardsBottomPadding)
            }
            .frame(maxHeight: .infinity)
            .onChange(of: state.selectedIndex) { _, newValue in
                guard items.indices.contains(newValue) else { return }
                withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(items[newValue].id, anchor: .center) }
            }
        }
    }

    @ViewBuilder private func card(_ item: ClipSummary, index: Int) -> some View {
        let isSelected = index == state.selectedIndex
        let isRevealed = state.revealed.contains(item.id)
        let onToggle = { toggleReveal(item.id) }
        if isSticker {
            CardView(
                item: item, index: index, query: state.query, isSelected: isSelected, isRevealed: isRevealed,
                isCompact: state.isCompact, store: model.storeForPreviews, model: model, onToggleReveal: onToggle,
                onTogglePin: { onTogglePin(item) })
        } else {
            SystemCardView(
                item: item, index: index, query: state.query, isSelected: isSelected, isRevealed: isRevealed,
                isCompact: state.isCompact, store: model.storeForPreviews, model: model, onToggleReveal: onToggle,
                onTogglePin: { onTogglePin(item) })
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            if state.query.isEmpty {
                Text("Copy something — it will appear here")
            } else {
                Text("Nothing matches “\(state.query)”")
            }
        }
        .font(isSticker ? Sticker.mono(14, weight: .bold) : .body)
        .foregroundStyle(isSticker ? AnyShapeStyle(Sticker.paper) : AnyShapeStyle(.secondary))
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

// MARK: Pins and editing

extension PickerView {
    /// Right-click on a card: pin or unpin, edit (text, links and colours) and delete.
    @ViewBuilder private func cardMenu(_ item: ClipSummary) -> some View {
        Button(item.isPinned ? "Unpin" : "Pin") { onTogglePin(item) }
        Button("Edit…") { onEdit(item) }
            .disabled(!item.isEditable)
        Divider()
        Button("Delete", role: .destructive) { onDelete(item) }
    }

    /// The editor over the cards while one is edited; the cards behind are dimmed and inert.
    @ViewBuilder private var editOverlay: some View {
        if let id = state.editingID, let item = model.items.first(where: { $0.id == id }) {
            ZStack {
                Rectangle()
                    .fill(.black.opacity(isSticker ? 0.45 : 0.25))
                    .contentShape(Rectangle())
                    .onTapGesture {}
                EditOverlay(item: item, state: state, onSave: onSaveEdit, onCancel: onCancelEdit)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 24)
            }
        }
    }
}

/// Thin area along the top edge; dragging it changes the strip height (remembered per mode).
private struct ResizeHandle: View {
    let onResize: (CGFloat) -> Void
    @State private var lastY: CGFloat = 0
    @Environment(\.pickerStyle) private var style

    var body: some View {
        Capsule()
            .fill(style == .sticker ? AnyShapeStyle(Sticker.paper.opacity(0.6)) : AnyShapeStyle(.tertiary))
            .frame(width: style == .sticker ? 44 : 40, height: 4)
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
