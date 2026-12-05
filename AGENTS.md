# AGENTS.md — rules for any coding agent working on copypasta

copypasta is a free, open-source macOS clipboard history app (native Swift, macOS 14–27). These rules apply to every agent and human contributor.

## Hard rules

- The app name is always lowercase: `copypasta`. Never `Copypasta`, in code strings, UI, docs, DMG or release names. (Swift type names such as `CopypastaCore` are identifiers, not the product name.)
- Bundle ID: `site.yamnyk.copypasta`.
- Never commit signing material or keys: `*.p12`, `*.pem`, Sparkle private keys, passwords. They live only in GitHub Actions secrets and on the maintainer's machine.
- The app is not sandboxed and is built without hardened runtime (self-signed, not notarized). Do not turn either on without a decision from the maintainer.

## Branches and pull requests

- `main` and `dev` are protected. Nobody pushes to them directly; every change lands through a pull request that passes CI.
- Work on a feature branch (`feat/...`, `fix/...`, `chore/...`) and open the PR into `dev`. Any branch may target `dev`.
- `main` accepts pull requests **only from `dev`**. The `branch-rule` CI check enforces this.
- A `dev` → `main` PR must carry exactly one label: `major`, `minor` or `patch`. The `version-label` check enforces this.
- Every merge into `main` publishes a release: CI computes the next semver from the last `v*` tag and the PR label, builds a universal DMG, signs it, updates the Sparkle appcast and creates the GitHub Release.

## Required CI checks

| Check | Runs on PRs into | What it does |
|---|---|---|
| `build-test` | dev, main | `xcodebuild test` for the app and `swift test` for `Packages/CopypastaCore` |
| `lint` | dev, main | SwiftLint and `swift-format lint --strict` |
| `branch-rule` | dev, main | fails a PR into `main` whose source is not `dev` |
| `version-label` | main | requires exactly one of `major` / `minor` / `patch` |
| `dmg-smoke` | main | unsigned universal build plus DMG, uploaded as an artifact |

## Versioning

- `CFBundleShortVersionString`: semver `major.minor.patch`, computed by CI. Do not edit it by hand.
- `CFBundleVersion`: the CI run number, always increasing (Sparkle compares it).

## Layout

- `copypasta.xcodeproj`: committed Xcode project (no generator).
- `App/`: SwiftUI and AppKit UI (panel, cards, settings, menu bar, onboarding).
- `App/Assets.xcassets`: app icon (`AppIcon`) and the menu bar glyph (`MenuBarIcon`: not a template; a black variant for light menu bars and a white one for dark, picked by appearance).
- `docs/`: the GitHub Pages site (served from `main`, `/docs`), favicons and the social preview card (`docs/assets/og.png`). The site is Ukrainian first, English second.
- `Packages/CopypastaCore/`: UI-free logic (storage, encryption, capture and history policies) with unit tests.
- `.github/workflows/`: `pr.yml` and `pr-label.yml` (checks), `release.yml` (publish on push to `main`).
- `Config/`: `Info.plist` (Sparkle keys, development region `uk`), `Signing.xcconfig` (ad-hoc by default; `Signing.local.xcconfig` is git-ignored).
- `App/Localizable.xcstrings`: UI strings, English source with Ukrainian translations. Ukrainian is the default UI language.
- `docs/manual-test-checklist.md`: run before calling a release done.
- `scripts/`: release helpers, tested in `scripts/test/`.

## Local commands

```sh
swift test --package-path Packages/CopypastaCore
xcodebuild -scheme copypasta test
swiftlint
swift-format lint --strict --recursive App AppTests Packages/CopypastaCore/Sources Packages/CopypastaCore/Tests
```
