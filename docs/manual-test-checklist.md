# copypasta manual test checklist

Run on macOS 27 before calling a release done. Tick each line.

## Install and permissions
- [ ] Fresh install from the DMG: Gatekeeper blocks, **Open Anyway** in Privacy & Security opens it.
- [ ] The Accessibility window appears at launch; **Open System Settings** opens the Accessibility pane; turning copypasta on switches the status to "Access granted ✓" within a second.
- [ ] **Later** closes the window; picking a card then only copies, and the "Copied — press ⌘V" hint appears.
- [ ] UI is Ukrainian by default; Settings > General > Language > English, **Restart Now**, UI is English.

## Capture and cards
- [ ] Copy plain text: a Text card appears first in ⌃⌘V.
- [ ] Copy formatted text from Safari or Pages: a Rich text card with formatting.
- [ ] Copy an image (screenshot to clipboard ⌃⇧⌘4): an Image card with thumbnail and pixel size.
- [ ] Copy a file in Finder: a File card with icon and name; two files show "+1".
- [ ] Copy a URL: a Link card with the domain.
- [ ] Copy `#3366FF`: a Color card with a swatch.
- [ ] Copy the same text twice: only one card, moved to the front.

## Picker
- [ ] ⌃⌘V opens the strip on the screen with the mouse cursor (test a second display).
- [ ] Works over a full-screen app.
- [ ] ← → move, ↩ pastes into TextEdit, the Safari address bar, VS Code and Terminal; focus stays in the target app.
- [ ] ⇧↩ pastes rich text as plain text.
- [ ] ⌘1–⌘9 select cards, also with the Ukrainian keyboard layout.
- [ ] ⌘⌫ deletes the selected card.
- [ ] Typing filters cards (case and accents ignored); Esc clears the search, a second Esc closes.
- [ ] Clicking outside closes the strip; clicking a card pastes it.
- [ ] Dragging the top edge resizes the strip; the height is remembered.

## Sensitive items
- [ ] Copy a password from 1Password or Bitwarden: the card shows a red star and lock, masked dots and a countdown.
- [ ] The eye button reveals it; closing the picker masks it again.
- [ ] Set the lifetime to 1 minute: the card disappears after a minute and the clipboard is empty (⌘V pastes nothing).
- [ ] Paste it from the picker: it is pasted, then deleted, and the clipboard is cleared about 1.5 s later.
- [ ] Turn on **Skip transient items**: transient copies no longer appear.

## Settings and menu
- [ ] History size 10: older cards beyond 10 are removed at once; a custom size (e.g. 37) works.
- [ ] Changing the hotkey in Shortcuts takes effect without a restart.
- [ ] Maximum item size 1 MB: a bigger image is not saved.
- [ ] Launch at login: after logging out and in, copypasta is running.
- [ ] Pause capture for 15 minutes from the menu: copies are not saved; **Resume capture** restores it.
- [ ] Clear history asks for confirmation and empties the strip.
- [ ] Appearance Light/Dark/System applies at once.

## Persistence and privacy
- [ ] History survives quitting copypasta and restarting the Mac.
- [ ] `strings ~/Library/Application\ Support/copypasta/history.sqlite | grep <something you copied>` finds nothing.

## Updates
- [ ] With the previous release installed, **Check for updates…** (or the daily check) installs the new release; afterwards paste still works without granting Accessibility again, and the Keychain asks at most once (**Always Allow**).
