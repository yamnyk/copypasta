import CopypastaCore
import SwiftUI

/// The strip: a top bar with search, then the cards, newest first.
struct PickerView: View {
    let model: AppModel
    @Bindable var state: PickerState
    let onPaste: (ClipSummary, Bool) -> Void
    let onResize: (CGFloat) -> Void
    let onOpenSettings: () -> Void

    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let items = state.filtered(model.items)
        VStack(spacing: 0) {
            ResizeHandle(onResize: onResize)
            topBar(count: items.count)
            if items.isEmpty {
                emptyState
            } else {
                cards(items)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { stripBackground }
        .onAppear { searchFocused = true }
        .onChange(of: state.query) { state.selectedIndex = 0 }
    }

    @ViewBuilder private var stripBackground: some View {
        if reduceTransparency {
            Color(nsColor: .windowBackgroundColor)
        } else if #available(macOS 26, *) {
            Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 0))
        } else {
            Rectangle().fill(.regularMaterial)
        }
    }

    private func topBar(count: Int) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $state.query)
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
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func cards(_ items: [ClipSummary]) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        CardView(
                            item: item,
                            index: index,
                            query: state.query,
                            isSelected: index == state.selectedIndex,
                            isRevealed: state.revealed.contains(item.id),
                            store: model.storeForPreviews,
                            model: model,
                            onToggleReveal: { toggleReveal(item.id) }
                        )
                        .id(item.id)
                        .onTapGesture { onPaste(item, false) }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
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
        .foregroundStyle(.secondary)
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

/// Thin area along the top edge; dragging it changes the strip height (remembered).
private struct ResizeHandle: View {
    let onResize: (CGFloat) -> Void
    @State private var lastY: CGFloat = 0

    var body: some View {
        Capsule()
            .fill(.tertiary)
            .frame(width: 40, height: 4)
            .frame(maxWidth: .infinity)
            .frame(height: 14)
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
