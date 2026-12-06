import SwiftUI

/// Top bar buttons whose labels and tooltips follow the current shortcuts.
extension PickerView {
    var compactButton: some View {
        Button(action: onToggleCompact) {
            Image(
                systemName: state.isCompact
                    ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left")
        }
        .help(
            state.isCompact
                ? Text("Compact mode (\(keyLabel(.compactOff)) to turn off)")
                : Text("Compact mode (\(keyLabel(.compactOn)))")
        )
        .accessibilityLabel(Text("Compact mode"))
        .accessibilityValue(state.isCompact ? Text("On") : Text("Off"))
    }

    /// Keeps the strip open through pastes and clicks outside, until Esc or the close button.
    var lockButton: some View {
        Button(action: onToggleLock) {
            Image(systemName: state.isLocked ? "lock.fill" : "lock.open")
        }
        .help(
            state.isLocked
                ? Text("Locked: stays open until Esc or ✕ (\(keyLabel(.lock)) to unlock)")
                : Text("Lock open (\(keyLabel(.lock)))")
        )
        .accessibilityLabel(Text("Lock the picker open"))
        .accessibilityValue(state.isLocked ? Text("On") : Text("Off"))
    }

    var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
        }
        .help(Text("Close (Esc)"))
        .accessibilityLabel(Text("Close"))
    }

    /// The current shortcut for `action` as text, e.g. "⌘L", or a dash when the user cleared it.
    func keyLabel(_ action: PickerBindings.Action) -> String {
        state.bindings.shortcuts[action]?.shortcut.description ?? "—"
    }
}
