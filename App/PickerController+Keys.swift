import AppKit
import CopypastaCore

// MARK: Keys

extension PickerController {

    func installKeyMonitor() {
        removeKeyMonitor()
        refreshBindings()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = Int(event.keyCode)
            let modifiers = event.modifierFlags
            let characters = event.characters
            let handled = MainActor.assumeIsolated {
                guard let self, self.isVisible else { return false }
                return self.handle(keyCode: keyCode, modifiers: modifiers, characters: characters)
            }
            return handled ? nil : event
        }
    }

    func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the key was handled here (and must not reach the search field).
    private func handle(keyCode: Int, modifiers: NSEvent.ModifierFlags, characters: String?) -> Bool {
        guard let action = PickerKey.action(keyCode: keyCode, modifiers: modifiers, bindings: bindings) else {
            return typeIntoSearch(characters, modifiers: modifiers)
        }
        perform(action)
        return true
    }

    /// Typing while the cards have focus goes back to search.
    private func typeIntoSearch(_ characters: String?, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard !state.isSearchFocused, let text = PickerFlow.typedText(characters, modifiers: modifiers) else {
            return false
        }
        state.query += text
        state.isSearchFocused = true
        return true
    }

    private func perform(_ action: PickerKey) {
        let items = state.filtered(model.items)
        let selected = items.indices.contains(state.selectedIndex) ? items[state.selectedIndex] : nil
        switch action {
        case .previous, .next, .select:
            moveSelection(action, count: items.count)
        case .paste(let plain):
            if let selected { paste(selected, plainText: plain) }
        case .delete:
            if let selected { delete(selected) }
        case .compact(let compact):
            setCompact(compact)
        case .lock:
            toggleLock()
        case .escape:
            switch PickerFlow.escape(searchFocused: state.isSearchFocused, query: state.query) {
            case .unfocusSearch: state.isSearchFocused = false
            case .close: hide()
            }
        }
    }

    private func delete(_ item: ClipSummary) {
        model.delete(item)
        state.selectedIndex = min(state.selectedIndex, max(state.filtered(model.items).count - 1, 0))
    }

    private func moveSelection(_ action: PickerKey, count: Int) {
        switch action {
        case .previous:
            state.selectedIndex = max(0, state.selectedIndex - 1)
        case .next:
            state.selectedIndex = min(max(count - 1, 0), state.selectedIndex + 1)
        case .select(let index) where index < count:
            state.selectedIndex = index
        default:
            break
        }
    }

    func toggleLock() {
        guard !state.isPreview else { return }
        state.isLocked.toggle()
        if model.settings.rememberLock { model.settings.lastLockState = state.isLocked }
    }

    func paste(_ item: ClipSummary, plainText: Bool) {
        guard !state.isPreview else { return }
        if PickerFlow.closesAfterPaste(locked: state.isLocked) {
            hide()
        } else {
            giveUpKey()
        }
        // Let the window server finish hiding the panel (or moving key away) before posting ⌘V.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.model.paste(item, plainText: plainText)
        }
    }

    /// Locked paste: the strip stays on screen but stops being key, so the synthetic ⌘V reaches the
    /// app the user was in. Ordering it out and straight back in, in the same run-loop turn, drops
    /// key status without a visible flicker. A click on the strip makes it key again.
    private func giveUpKey() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        panel.orderFrontRegardless()
    }
}
