<p align="center">
  <img src="docs/assets/icon-256.png" width="160" height="160" alt="copypasta icon">
</p>

<h1 align="center">copypasta</h1>

<p align="center"><a href="https://yamnyk.github.io/copypasta/">yamnyk.github.io/copypasta</a></p>

A free, open-source clipboard history for macOS. It keeps your last copies (10, 20, 50, 100, or any number up to 500) and lets you pick one before pasting.

- **⌘C** works as usual; every copy is saved to an encrypted local history.
- **⌘V** works as usual and pastes the latest copy.
- **⌃⌘V** (configurable) opens a strip of cards at the bottom of the screen. Pick one with the arrow keys, ⌘1–9, search or the mouse, and it pastes into the app you were in. **Settings > Appearance** switches between the sticker style and the plain system look (Style), sets how dark the strip's background is (Background tint) and whether it opens in compact mode (smaller cards, no key hints); the button in the strip's top bar, or ⌘− and ⌘=, switches compact mode for that one opening. The strip spans the full screen width, over a Dock on the left or right.
- **Lock** (⌘L or the lock button) keeps the strip open while you paste several items in a row: after each paste it stays on screen, and a click on it brings the keyboard back. Clicking outside doesn't close it; Esc, the close button (✕) or ⌃⌘V do. **Settings > General > Remember lock between openings** keeps the lock from one opening to the next.
- **Pin** (⌘P, the pin button on hover, or right-click > Pin) keeps a card at the front of the strip, with a folded corner and a warm tint, until you unpin it; then it moves through the history like any other copy. The most recently pinned card comes first. Up to 5 pins by default (**Settings > General > Pinned items**, 1–9; going above 5 asks first), and never more than half the history size. Pins count toward the history size but are never pruned, and **Clear history** keeps them. A pinned sensitive item stops expiring until you unpin it; then its countdown starts again.
- **Edit** (⌘E or right-click > Edit…) changes a text, link or colour card in place: ⌘↩ saves, Esc cancels, and the strip stays open until you do one of them. An edit can't turn a link or colour into something else. Formatted text, images, files and sensitive items can't be edited.
- **What's new** in the menu bar lists the changes in every release.

Supports macOS 14 Sonoma through macOS 27, on Apple silicon and Intel. The UI is in Ukrainian by default, with English available in Settings.

## Install

1. Download the latest `copypasta-<version>.dmg` from [Releases](https://github.com/yamnyk/copypasta/releases/latest).
2. Open the DMG and drag **copypasta** to **Applications**.
3. Open copypasta from Applications. macOS blocks it the first time, because copypasta is not notarized by Apple (that needs a paid developer account).
4. Open **System Settings > Privacy & Security**, scroll to **Security**, and click **Open Anyway** next to the copypasta message. Confirm with your password. The button stays there for about an hour after the first attempt.

Advanced alternative to step 4: `xattr -dr com.apple.quarantine /Applications/copypasta.app`. It removes the download flag; only do this if you trust the DMG.

## Grant Accessibility access

copypasta pastes the card you pick by pressing ⌘V for you, which macOS only allows with Accessibility access. On first launch copypasta shows a window with an **Open System Settings** button:

1. Click **Open System Settings**.
2. In **Privacy & Security > Accessibility**, turn on **copypasta**.
3. The window switches to "Access granted ✓" by itself.

Without access, picking a card only copies it, and a hint asks you to press ⌘V.

## What it saves

- Text, rich text, images, files (as references), links and colors, each with its own card.
- Copies are encrypted (AES-GCM) in `~/Library/Application Support/copypasta/`. The key is in your login Keychain.
- Items that password managers mark as concealed or transient are saved masked with a red star. They are deleted after you paste them from the picker, or when their lifetime ends (30 minutes by default), and then also cleared from the clipboard. Pinned ones stay until you unpin them.
- Copies larger than the maximum item size (10 MB by default) are not saved.

## Keys in the picker

| Key | Action |
|---|---|
| ← → ↑ ↓ | Move between cards |
| ↩ | Paste |
| ⇧↩ | Paste as plain text |
| ⌘1 – ⌘9 | Select card 1–9 |
| ⌘⌫ | Delete the selected card |
| ⌘− / ⌘= | Compact mode on / off (also ⌘+ and the keypad − and +) |
| ⌘L | Lock the strip open |
| ⌘P | Pin or unpin the selected card |
| ⌘E | Edit the selected card (⌘↩ saves, Esc cancels) |
| Esc | Leave search (the filter stays), then close |
| Typing | Search (also brings focus back to search after Esc) |

Every key except the arrows, ↩ and Esc can be changed in **Settings > Shortcuts**, including the modifier for 1–9. Shortcuts need ⌘, ⌥ or ⌃; one that is already taken is refused with the name of the action using it. **Reset All Shortcuts** restores the defaults.

## Updates

copypasta checks for updates daily and installs them silently (Sparkle). After an update, macOS may ask once whether copypasta may use its Keychain item. Click **Always Allow**. If you click **Deny**, copypasta can't read your history and offers to try again or start a new, empty history.

## Troubleshooting

- **Picking a card doesn't paste.** Check that copypasta is on in **Privacy & Security > Accessibility**. If it is on but pasting still fails, select copypasta, remove it with **−**, and add it again (the copypasta menu has **Grant Accessibility access…**).
- **"Another app has Secure Input on".** Some apps (password fields, Terminal's Secure Keyboard Entry) block simulated key presses. The item is copied; press ⌘V yourself.
- **Hotkey doesn't work in password fields.** Shortcuts that use only ⌥ and ⇧ are blocked by macOS there; pick one with ⌘ or ⌃ in **Settings > Shortcuts**.

## Contributing

See [AGENTS.md](AGENTS.md) for the branch model, PR labels and CI checks. Short version:

1. Branch off `dev` (`feat/...`, `fix/...`, `chore/...`) and open a PR into `dev`. CI must pass.
2. To release, open a PR from `dev` into `main` with exactly one label: `major`, `minor` or `patch`.
3. Merging it publishes the release: CI computes the version, builds a signed universal DMG, updates the Sparkle appcast and creates the GitHub Release.

Build locally:

```sh
swift test --package-path Packages/CopypastaCore
xcodebuild -project copypasta.xcodeproj -scheme copypasta test
```

Local builds are ad-hoc signed unless you add `Config/Signing.local.xcconfig` (git-ignored) with your own signing identity. Ad-hoc builds lose the Accessibility permission on every rebuild.

## License

[MIT](LICENSE)
