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
- [ ] Settings > Appearance has no Light/Dark/System control; `defaults read site.yamnyk.copypasta appearance` says the key does not exist.
- [ ] **Background tint** at 0%, 50% (default) and 100% visibly changes how black the strip is, on macOS 26+ (Liquid Glass) and, if available, on macOS 14–25.
- [ ] **Compact mode by default** on: the picker opens compact (180 pt cards, no hint bar).

## Sticker style
- [ ] With text from Terminal, a 1Password password, an image, a link from Safari and `#FF1F1F` in history, a screenshot of the picker matches `mockup.png` in the sticker-picker plan folder: white top line, black strip, cream cards with ink borders and white rings, ⌘1–⌘5 badges, tilted cards, the selected card straight, lifted, with an acid-yellow outline.
- [ ] The password card is black with a red ring, a red star, the eye button under the star and an acid countdown; when selected it has both the red ring and the yellow outline.
- [ ] Each card shows its kind in Unbounded capitals with its size info (characters, image size or bytes) next to it, and the source app icon and name with the time at the bottom.
- [ ] The top bar shows the configured hotkey as keycaps (change it in Shortcuts and reopen), the search field, item count, compact toggle, pause and settings; the hint bar shows move, paste, plain text, jump to card, delete and close.
- [ ] ⌘− turns compact mode on and ⌘= (or ⌘+) turns it off; plain − and = still type into search; the hint bar shows "⌘ − компактно".
- [ ] A wide screenshot and a tall image both fit inside their card, framed, without covering the label or footer.
- [ ] The compact toggle switches modes for this opening only; each mode remembers its own dragged height; the next opening follows **Compact mode by default**.
- [ ] At the minimum height of each mode, nothing is clipped: badges, the lifted card and the yellow outline are fully visible.
- [ ] A strip height saved before this version (e.g. 290 pt) opens at the new minimum.
- [ ] Reduce Transparency: the strip is solid black and the tint slider has no effect.
- [ ] Reduce Motion: cards are straight and the selected card does not lift.
- [ ] Increase Contrast: card labels, size info and app names are full ink (or full paper on the password card), not dimmed.
- [ ] With the system in light mode, the picker still looks the same (always the sticker style).

## Style switch
- [ ] Settings > Appearance > Style is **Стікери** (Sticker) on a fresh install and after updating.
- [ ] **Системний** (System): the picker looks like v0.1 — glass or material strip, plain rounded cards with an accent border, system fonts, app icon and kind capsule on top, size and ⌘N at the bottom; no white top line.
- [ ] System style follows the system: light strip in light mode, dark in dark mode.
- [ ] System style, Background tint 0%: pure glass; 50%: half the window colour; Reduce Transparency: solid window colour.
- [ ] System style: compact mode (button, ⌘−/⌘=), the hint bar and the hotkey keycaps work, drawn as small system badges.
- [ ] A strip height dragged in System style (below 394 pt) is kept when switching to Sticker and back; Sticker opens at its own minimum meanwhile.
- [ ] Switching back to **Стікери** restores the sticker look unchanged.

## Live preview in Settings
- [ ] Opening Settings (menu bar or the strip's gear) shows the strip behind the Settings window, with real cards.
- [ ] Changing Style, Background tint, Compact mode by default or a height Reset updates the strip at once.
- [ ] While Settings is open, clicking a card pastes nothing and typing goes to Settings.
- [ ] Closing Settings leaves the strip open and usable: arrows move, Return pastes into the app you were in before.

## Persistence and privacy
- [ ] History survives quitting copypasta and restarting the Mac.
- [ ] `strings ~/Library/Application\ Support/copypasta/history.sqlite | grep <something you copied>` finds nothing.

## Updates
- [ ] With the previous release installed, **Check for updates…** (or the daily check) installs the new release; afterwards paste still works without granting Accessibility again, and the Keychain asks at most once (**Always Allow**).
