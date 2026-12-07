# copypasta manual test checklist

Run on macOS 27 before calling a release done. Tick each line.

## Install and permissions
- [ ] Fresh install from the DMG: Gatekeeper blocks, **Open Anyway** in Privacy & Security opens it.
- [ ] The Accessibility window appears at launch; **Open System Settings** opens the Accessibility pane; turning copypasta on switches the status to "Access granted ✓" within a second.
- [ ] **Later** closes the window; picking a card then only copies, and the "Copied — press ⌘V" hint appears.
- [ ] UI is Ukrainian by default; Settings > General > Language > English, **Restart Now**, UI is English.
- [ ] Fresh install: after access is granted, **Next** shows "How the picker works"; **Done** closes it; it does not come back on the next launch, and "What's new" never appears.
- [ ] Update from the previous release: "What's new" appears once at first launch (Dock fix, lock, close button, Esc, configurable shortcuts); **Open Shortcuts Settings** opens Settings on Shortcuts; it does not appear on the next launch.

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
- [ ] Dock on the left, then on the right: the strip touches both screen edges and covers the Dock. Dock at the bottom: the strip sits right above it. Dock hidden: the strip reaches the bottom.
- [ ] Works over a full-screen app.
- [ ] ← → move, ↩ pastes into TextEdit, the Safari address bar, VS Code and Terminal; focus stays in the target app.
- [ ] ⇧↩ pastes rich text as plain text.
- [ ] ⌘1–⌘9 select cards, also with the Ukrainian keyboard layout.
- [ ] ⌘⌫ deletes the selected card.
- [ ] Typing filters cards (case and accents ignored); Esc leaves the search and keeps the filter, typing a letter goes back to search and appends it, a second Esc closes.
- [ ] Clicking outside closes the strip; clicking a card pastes it.
- [ ] The close button (✕, right end of the top bar) closes the strip, in both styles.

## Lock
- [ ] ⌘L and the lock button toggle the lock; the button shows the on state; the tooltip and the hint bar show the current lock key.
- [ ] Locked: clicking another app leaves the strip visible; ↩ pastes into TextEdit, Safari, Terminal and VS Code, the strip stays visible and typing goes to the target app; clicking the strip and pasting again works.
- [ ] Locked: ⌃⌘V closes; Esc (twice with search text) closes; ✕ closes.
- [ ] Locked across a desktop switch: the strip comes back on the new desktop.
- [ ] Without **Remember lock between openings**, every opening starts unlocked. With it on, closing while locked opens locked next time; unlocking and closing opens unlocked.
- [ ] Settings preview: lock and close buttons are drawn but do nothing.
- [ ] Dragging the top edge resizes the strip; the height is remembered.

## Pins
- [ ] ⌘P, the hover pin button and right-click > Pin each pin a card; the same unpin it. Pinned cards have a folded top-left corner and warm tint in both styles, light and dark.
- [ ] The newest pin comes first; a thin divider with a soft shadow separates pins from the history, and disappears when nothing is pinned. Reduce Transparency and Increase Contrast give a plain line.
- [ ] With the default cap, a 6th pin is refused with a toast. **Settings > General > Pinned items**: raising it above 5 shows the alert; **Revert** restores the old value, **Keep** keeps it.
- [ ] Lowering **Pinned items** below the number of pins, or the history size below 2 × pins, is refused with a red note.
- [ ] History size 10 with 5 pins: copying more keeps all 5 pins and 5 newest others. **Clear history** keeps the pins and its dialog says so.
- [ ] Copying a pinned item's text again keeps it pinned in the same place.
- [ ] Searching shows matching pins first.
- [ ] A pinned sensitive item shows no countdown and does not expire, and pasting it does not delete it. After unpinning, it expires after the full lifetime.

## Edit
- [ ] ⌘E or right-click > Edit… on a text card opens the editor over the strip; the app you were in stays frontmost (its name in the menu bar).
- [ ] While editing, clicking outside, ⌃⌘V, ✕ and Esc-to-close don't close the strip; ↩ adds a new line; Esc cancels; ⌘↩ saves; after that the strip closes normally.
- [ ] Editing a link into plain words, or a text into `#ff0000`, is refused with a message.
- [ ] Editing into the text of another card leaves one card (pinned if either was). Editing into a stored password's text is refused.
- [ ] Edit is disabled for formatted text, images, files and sensitive items; ⌘E on them shows a toast.

## Intro windows
- [ ] After updating from 0.1.1: What's new opens and stays on screen until OK or the close button, also after 10 s and after clicking another app. If Accessibility has to be granted again, its window opens after What's new closes, not on top of it.
- [ ] Fresh install (no history, `defaults delete site.yamnyk.copypasta`): onboarding stays until dismissed and its last step mentions ⌘P and ⌘E; What's new does not open.
- [ ] Menu bar > **What's new** opens the window any time, with 0.2.0, 0.1.1 and 0.1.0, newest first.

## Sensitive items
- [ ] Copy a password from 1Password or Bitwarden: the card shows a red star and lock, masked dots and a countdown.
- [ ] The eye button reveals it; closing the picker masks it again.
- [ ] Set the lifetime to 1 minute: the card disappears after a minute and the clipboard is empty (⌘V pastes nothing).
- [ ] Paste it from the picker: it is pasted, then deleted, and the clipboard is cleared about 1.5 s later.
- [ ] Turn on **Skip transient items**: transient copies no longer appear.

## Settings and menu
- [ ] History size 10: older cards beyond 10 are removed at once; a custom size (e.g. 37) works.
- [ ] Changing the hotkey in Shortcuts takes effect without a restart.
- [ ] Shortcuts tab lists arrows, ↩ and Esc as fixed, and recorders for plain-text paste, lock, compact on, compact off, delete, pin and edit, plus ⌃⌥⇧⌘ toggles for 1–9.
- [ ] Record ⌥K for lock: ⌥K locks in the picker, the tooltip and hint bar say ⌥K, ⌘L types into search.
- [ ] Record ⌘L (lock's key) for delete: refused with a message naming "Lock the picker open". Record ⌘3 for anything: refused, names "Select card 1–9".
- [ ] 1–9 modifier ⌥ only: ⌥1–9 select cards, ⌘1–9 don't; turning off the last of ⌃⌥⌘ is refused with a message.
- [ ] Recording a key without ⌘, ⌥ or ⌃ beeps and is not saved.
- [ ] **Reset All Shortcuts** restores every default, including ⌃⌘V and ⌘ for 1–9.
- [ ] Maximum item size 1 MB: a bigger image is not saved.
- [ ] Launch at login: after logging out and in, copypasta is running.
- [ ] Pause capture for 15 minutes from the menu: copies are not saved; **Resume capture** restores it.
- [ ] Clear history asks for confirmation and empties the strip except pinned cards.
- [ ] Settings > Appearance has no Light/Dark/System control; `defaults read site.yamnyk.copypasta appearance` says the key does not exist.
- [ ] **Background tint** at 0%, 50% (default) and 100% visibly changes how black the strip is, on macOS 26+ (Liquid Glass) and, if available, on macOS 14–25.
- [ ] **Compact mode by default** on: the picker opens compact (180 pt cards, no hint bar).

## Sticker style
- [ ] With text from Terminal, a 1Password password, an image, a link from Safari and `#FF1F1F` in history, a screenshot of the picker matches `mockup.png` in the sticker-picker plan folder: white top line, black strip, cream cards with ink borders and white rings, ⌘1–⌘5 badges, tilted cards, the selected card straight, lifted, with an acid-yellow outline.
- [ ] The password card is black with a red ring, a red star, the eye button under the star and an acid countdown; when selected it has both the red ring and the yellow outline.
- [ ] Each card shows its kind in Unbounded capitals with its size info (characters, image size or bytes) next to it, and the source app icon and name with the time at the bottom.
- [ ] The top bar shows the configured hotkey as keycaps (change it in Shortcuts and reopen), the search field, item count, lock, compact toggle, pause, settings and close; the hint bar shows move, paste, plain text, jump to card, delete, compact, lock and close.
- [ ] ⌘− (or keypad −) turns compact mode on and ⌘= (or ⌘+, keypad +) turns it off; plain − and = still type into search; the hint bar shows "⌘ − компактно". With compact off recorded as ⌥=, ⌥+ and ⌥ keypad+ work too.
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
