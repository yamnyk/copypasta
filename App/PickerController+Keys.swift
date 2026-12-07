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
        if state.isEditing {
            switch PickerFlow.editKey(keyCode: keyCode, modifiers: modifiers) {
            case .save: saveEdit()
            case .cancel: state.endEdit()
            case nil: return false
            }
            return true
        }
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
        case .lock, .pin, .edit:
            performToggle(action, on: selected)
        case .escape:
            switch PickerFlow.escape(searchFocused: state.isSearchFocused, query: state.query) {
            case .unfocusSearch: state.isSearchFocused = false
            case .close: hide()
            }
        }
    }

    /// The lock, pin and edit actions.
    private func performToggle(_ action: PickerKey, on selected: ClipSummary?) {
        switch action {
        case .lock: toggleLock()
        case .pin: if let selected { togglePin(selected) }
        case .edit: if let selected { beginEdit(selected) }
        default: break
        }
    }

    func togglePin(_ item: ClipSummary) {
        guard !state.isPreview, !state.isEditing else { return }
        model.togglePin(item)
        // Keep the same card selected after it moves into or out of the pinned group.
        if let index = state.filtered(model.items).firstIndex(where: { $0.id == item.id }) {
            state.selectedIndex = index
        }
    }

    /// Opens the edit overlay on a text, link or colour card.
    func beginEdit(_ item: ClipSummary) {
        guard !state.isPreview, !state.isEditing else { return }
        guard item.isEditable else {
            model.onToast?(String(localized: "Only text, links and colours can be edited."))
            return
        }
        if let index = state.filtered(model.items).firstIndex(where: { $0.id == item.id }) {
            state.selectedIndex = index
        }
        state.beginEdit(item, text: model.plainText(of: item))
    }

    func saveEdit() {
        guard let id = state.editingID, let item = model.items.first(where: { $0.id == id }) else {
            state.endEdit()
            return
        }
        do {
            try model.edit(item, text: state.editText)
            state.endEdit()
        } catch {
            state.editError = Self.message(for: error)
        }
    }

    static func message(for failure: ClipEditing.Failure) -> String {
        switch failure {
        case .notEditable: String(localized: "Only text, links and colours can be edited.")
        case .kindChanged(let from, _):
            switch from {
            case .link: String(localized: "This has to stay a single link.")
            case .color: String(localized: "This has to stay a hex colour, like #FF8800.")
            default: String(localized: "This text would turn into a link or a colour. Keep it plain text.")
            }
        case .duplicatesSensitive: String(localized: "A sensitive item already holds this text, so it can't be saved.")
        case .empty: String(localized: "The text can't be empty.")
        case .notFound, .storage: String(localized: "The edit couldn't be saved.")
        }
    }

    func deleteFromMenu(_ item: ClipSummary) {
        guard !state.isPreview, !state.isEditing else { return }
        delete(item)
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
        guard !state.isPreview, !state.isEditing else { return }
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
