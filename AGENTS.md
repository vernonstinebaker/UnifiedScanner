# AGENTS.md — UnifiedScanner

Guidance for AI coding agents working on **UnifiedScanner** (`~/Programming/Swift/UnifiedScanner`).

> UnifiedScanner is a SwiftUI app that unifies the strongest capabilities from the legacy BonjourScanner and netscan prototypes into a single, modern network discovery experience for Apple platforms. It combines multi-sour

<!-- FLEET-STANDARDS-BEGIN -->
## Fleet Standards & Alignment (2026-12-29)

Reference repositories: `~/Programming/Swift/AGENTS.md`, `~/Programming/Swift/LLMChat`, `~/Programming/Swift/llmserverplus`, `~/Programming/Swift/Stationhouse`, and `~/Programming/Swift/fleet-docs`.

### Visibility & Privacy
- **Visibility tier:** Public + Portfolio (existing portfolio entry)
- **Source of truth:** Gitea (`git@orangepi:vds/UnifiedScanner.git` — verify exact repo name) with GitHub push mirror (`sync_on_commit: true`, `interval: "8h0m0s"`).
- **Portfolio:** Update `~/Programming/Websites/portfolio` (`index.html`, `projects/`, `assets/`, `data/stats-config.json`, `data/stats.js`) following `portfolio/AGENTS.md` and `portfolio/PLAN.md`.
- **License:** MIT (keep existing `LICENSE` intact).
- **Redaction:** Never expose private hostnames, LAN/Tailscale IPs, team IDs, tokens, or personal paths in code, fixtures, screenshots, or docs. Never mention Gitea, `orangepi`, or local paths in public portfolio HTML/SVG.
- **Current remotes:** `git@github.com:vernonstinebaker/UnifiedScanner.git, git@orangepi:vds/UnifiedScanner.git`

### Skills to Consult
Load the relevant skills from `~/.agents/skills/` before editing code or tests:
`swiftui-specialist`, `swiftui-whats-new-27`, `modernize-tests`, `audit-xcode-security-settings`, `device-interaction`, `llmchat-mac-settings-ui` (for macOS Settings screens).

### Architecture & Code Style
- **Swift 6 strict concurrency**; target SDK 27 / current macOS & iOS deployment targets where feasible.
- **State management:** `@MainActor @Observable` (avoid `ObservableObject` and Combine for new/migrated state).
- **UI-free core logic:** Keep reusable parsers, models, networking, and DTOs Foundation-only (e.g., `<App>Kit` SwiftPM library) with zero SwiftUI/UIKit imports.
- **Testing:** Prefer **Swift Testing** (`@Suite`, `@Test`, `#expect`) following a strict TDD loop (Red → Green → Refactor) plus mutation checks on critical invariants.
- **Lint & format:** Match sibling Swift repos with `.swiftlint.yml` (`swiftlint --strict`) and `.swiftformat` (`swiftformat --lint`). One primary type per file; no force-unwraps in production code.
- **Authoritative plan:** Keep `PLAN.md` (including its Session Recovery & Status Ledger) updated at every milestone.
- **UI testing & screenshots:** Skip macOS/iOS UI tests (`*UITests` / `*MacUITests`) and interactive Simulator launches on the headless build host (to avoid taking over the screen); run UI tests and screenshot capture on the remote desktop Mac over SSH, staging in `/tmp`, and shut down booted simulators immediately afterward.

### Xcode Project, Signing & Versioning
- **Xcode project format:** Xcode 27.2 JSON `project.xcproj` (never `project.pbxproj`, never XcodeGen). Canonicalize with `xcprojformatter --update` after edits; use `xcodeproj` CLI for settings/targets/groups.
- **Signing:** Never commit `DEVELOPMENT_TEAM` in the project file. Use `Config/Signing.xcconfig` (`#include? "Local.xcconfig"`), a gitignored `Config/Local.xcconfig` symlink to `/Users/vds/Config/Local.xcconfig`, and a committed `Config/Local.xcconfig.example` placeholder (see `fleet-docs/docs/xcode-local-xcconfig.md`).
- **App versioning (`Inject Git Version`):** Conditional build phase writing `CFBundleShortVersionString` = `YYYY.M.D`, `CFBundleVersion` = `YYYYMMDDNN`, and `GitCommit` = short hash **only when changed** (preserving the incremental CodeSign seal). Display all three in Settings/About (see `fleet-docs/docs/app-versioning.md`). Deploy macOS bundles with `ditto` and verify `codesign --verify --deep --strict`.
- **App icon:** Add a custom app icon (`Assets.xcassets/AppIcon.appiconset/` + `docs/assets/AppIcon-1024.png`) if missing; **leave existing app icons untouched**.
- **Release & deploy:** Build for Release (0 warnings, verified `codesign --verify --deep --strict`), deploy to the appropriate platforms/devices (using `ditto` for macOS `.app` bundles; log human-gated device/store steps in `NEEDS_HUMAN.md`), update docs, commit, and push to Gitea.
<!-- FLEET-STANDARDS-END -->
