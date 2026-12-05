# CLAUDE.md — copypasta

Free, open-source macOS clipboard history app. Native Swift (SwiftUI + AppKit), macOS 14–27, menu bar only. ⌃⌘V opens a strip of cards at the bottom of the screen; picking one pastes it into the previous app.

**Read `AGENTS.md` first.** It holds the binding rules: lowercase name, branch model (feature → `dev` → `main`, both protected, `main` only from `dev`), required PR labels, CI checks, and what never gets committed.

## Planning files

- `.plan/v1/` is git-ignored and holds the plan-mode prompt (`prompt.md`), the devil's advocate log (`da-log.md`), the task status mirror (`status.md`) and deferred items (`deferred.md`).
- The approved build plan: `~/.claude/plans/sparkling-enchanting-robin.md`.
- Decisions in `.plan/v1/prompt.md` and `da-log.md` are settled; don't reopen them.

## Stack

- Storage: SQLite via GRDB, `secure_delete` on, every content column AES-GCM encrypted (CryptoKit). The key is in the file-based Keychain.
- Hotkey: sindresorhus/KeyboardShortcuts. Updates: Sparkle 2 (EdDSA, no XPC services). Launch at login: `SMAppService.mainApp`.
- Signing: one stable self-signed certificate (CI secret), no hardened runtime, not notarized.

## Conventions

- Use `trash` instead of `rm`.
- Ask before running `gh` commands that change GitHub state (repo, rulesets, labels, secrets, releases).
