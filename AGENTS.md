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

## CI checks

Each check is its own job, so it shows as its own row on the pull request. The branch rulesets require only `ci-ok` (on `dev` and `main`) and `version-label` (on `main`). `ci-ok` waits for every other job in `pr.yml` and fails if any of them failed or was cancelled, or if a job is missing from its `needs`. A new job in `pr.yml` must be added to `ci-ok`'s `needs`; the rulesets never change.

| Check | Workflow | Runs on PRs into | Runner | What it does |
|---|---|---|---|---|
| `branch-rule` | `pr.yml` | dev, main | ubuntu | fails a PR into `main` whose source is not `dev` |
| `core-tests` | `pr.yml` | dev, main | macOS | `swift test` for `Packages/CopypastaCore` |
| `app-tests` | `pr.yml` | dev, main | macOS | `xcodebuild test` for the app |
| `script-tests` | `pr.yml` | dev, main | ubuntu | `scripts/test/test-next-version.sh` |
| `swiftlint` | `pr.yml` | dev, main | macOS | `swiftlint --strict`, SwiftLint pinned in `pr.yml` (`SWIFTLINT_VERSION`, sha256-checked) |
| `swift-format` | `pr.yml` | dev, main | macOS | `xcrun swift-format lint --strict`, the swift-format bundled with `XCODE_VERSION` |
| `actionlint` | `pr.yml` | dev, main | ubuntu | lints the workflows (pinned `ACTIONLINT_VERSION`) |
| `zizmor` | `pr.yml` | dev, main | ubuntu | security audit of the workflows (pinned `ZIZMOR_VERSION`) |
| `dmg-smoke` | `pr.yml` | main (skipped on dev) | macOS | unsigned universal build plus DMG, uploaded as an artifact |
| `ci-ok` | `pr.yml` | dev, main | ubuntu | the gate; **required** |
| `version-label` | `pr-label.yml` | main | ubuntu | requires exactly one of `major` / `minor` / `patch`; **required** on main |

The release workflow runs as three jobs: `version` (ubuntu, next semver), `build` (macOS: signed universal build, DMG, Sparkle appcast, uploaded as an artifact) and `publish` (ubuntu: tag and GitHub Release). It publishes only on a push to `main`. A PR that changes `release.yml` or `scripts/next-version.sh`, or a manual run, does a dry-run: `version` and `build` run with the real signing keys, and `publish` is skipped.

Every action is pinned to a commit SHA; Dependabot (`.github/dependabot.yml`) proposes updates into `dev` weekly.

## Versioning

- `CFBundleShortVersionString`: semver `major.minor.patch`, computed by CI. Do not edit it by hand.
- `CFBundleVersion`: the CI run number, always increasing (Sparkle compares it).

## Layout

- `copypasta.xcodeproj`: committed Xcode project (no generator).
- `App/`: SwiftUI and AppKit UI (panel, cards, settings, menu bar, onboarding).
- `App/Assets.xcassets`: app icon (`AppIcon`) and the menu bar glyph (`MenuBarIcon`: not a template; a black variant for light menu bars and a white one for dark, picked by appearance).
- `docs/`: the GitHub Pages site (served from `main`, `/docs`), favicons and the social preview card (`docs/assets/og.png`). The site is Ukrainian first, English second.
- `Packages/CopypastaCore/`: UI-free logic (storage, encryption, capture and history policies) with unit tests.
- `.github/workflows/`: `pr.yml` and `pr-label.yml` (checks), `release.yml` (publish on push to `main`, dry-run on PRs that change it). `.github/dependabot.yml`: action updates.
- `Config/`: `Info.plist` (Sparkle keys, development region `uk`), `Signing.xcconfig` (ad-hoc by default; `Signing.local.xcconfig` is git-ignored).
- `App/Localizable.xcstrings`: UI strings, English source with Ukrainian translations. Ukrainian is the default UI language.
- `docs/manual-test-checklist.md`: run before calling a release done.
- `scripts/`: release helpers, tested in `scripts/test/`.

## Local commands

```sh
swift test --package-path Packages/CopypastaCore
xcodebuild -scheme copypasta test
scripts/test/test-next-version.sh
swiftlint --strict
xcrun swift-format lint --strict --recursive App AppTests Packages/CopypastaCore/Sources Packages/CopypastaCore/Tests Packages/CopypastaCore/Package.swift
actionlint
uvx zizmor --offline .
```
