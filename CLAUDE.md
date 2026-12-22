# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Weeks (repo name "onelife", shown as "Onelife" in the designs) is an iOS app that shows your life as a grid of weeks, with a morning challenge gate and website blocking. SwiftUI and SwiftData, iOS 17+, iPhone only, no third-party dependencies, no server.

- Design file: [Onelife Elements on Figma](https://www.figma.com/design/ZVYFLTnhdZjQYpOZu115Dt/Onelife-Elements?node-id=27-2&m=dev) (file key `ZVYFLTnhdZjQYpOZu115Dt`, node `27:2`)
  - App screens are on the page "Onelife · App" (`46:126`), in sections by tab. The linked node is the onboarding page.
  - **The code follows Figma** ("Onelife": light, green accent, a tab bar with Today, Life, Pauses, Settings). Match Figma exactly when building or restyling screens.
- Feature backlog and inspiration: [ideas.md](ideas.md). Read it before proposing or planning a feature. It is a list of options, not a commitment.
- The GitHub repo is public.

## Commands

No linter or formatter is configured.

```sh
# All tests
xcodebuild test -project Weeks.xcodeproj -scheme Weeks -destination 'platform=iOS Simulator,name=iPhone 17 Pro'

# One class or one test
... -only-testing:WeeksTests/BlocklistTests
... -only-testing:WeeksTests/BlocklistTests/testStopsAtTheLimit

# Build only
xcodebuild build -project Weeks.xcodeproj -scheme Weeks -destination 'generic/platform=iOS Simulator'
```

To see a screen, build with `-derivedDataPath <dir>`, then:

```sh
xcrun simctl install booted <dir>/Build/Products/Debug-iphonesimulator/Weeks.app
xcrun simctl launch booted com.example.weeks -seedProfile 1
xcrun simctl io booted screenshot out.png
```

Debug-only launch arguments:

- `-seedProfile 1` skips onboarding with sample data.
- `-tab today|life|pauses|settings`, `-segment whole|ahead|websites`, `-screen <name>` (names are in `AppShell`, e.g. `howSpent`, `alarm`, `logMoment`).
- `-startStep 0...23` (onboarding), `-zoomPhase 0...4`.
- `-challenge mathSprint|pushups|brushTeeth`, `-gateStep challenge|won`, `-pauseStep shield|breathe|own|choose|chose|limit|switchBack`, `-morningGateEnabled 1`.

Prefer a temporary simulator (`simctl create`, delete afterwards) over the user's booted one when seeding data.

Folders are Xcode synchronized groups: new files are picked up without editing `project.pbxproj`.

## Architecture

`RootView` is the router and the only place app-wide state is combined: onboarding if there is no finished profile, `GateView` if the morning gate is locked, otherwise `AppShell`. It also pushes the active blocklist to `WebBlocker`. `AppShell` owns the tab bar and a `NavigationStack`; screens navigate through `Router` and the `Route` enum.

`Core/` holds logic with no views, and is what the tests cover. Put rules there and keep views thin.

**Time model.** `TimePlan` (weekday and optional weekend hours, later life stages, retirement) feeds `TimeAllocation`, which splits the remaining weeks into the grid's colored segments. `LifeMath` defines the conventions: a week is 7 days counted from the birthday (not a calendar week), a grid row is 52 weeks and counts as one year of age, `weeksLeft` excludes the current week.

**Storage.**
- SwiftData models live in `Core/Persistence/Schema.swift` inside versioned enums, with app-wide typealiases in `Store.swift`. Never edit `SchemaV1`. A change to a model means a new schema version and a migration stage (`SchemaV2` stores already exist on dev devices). `SchemaV3` adds moments, pauses, planned and reviewed weeks and chapters; unchanged models are still listed from V2.
- Records about a life week are keyed with `LifeMath.weekKey` (its middle day), so a time zone change keeps them in place.
- `TimePlan` is JSON in `UserProfile.planData`. New properties on `TimePlan`, `WeekPlan` or `LifeStage` must be optional: a default value does not make synthesized decoding tolerate a missing key, and a failed decode silently falls back to the single-day legacy columns.
- Per-week notes are keyed by date (`yyyymmdd`), not week index, so editing the birthdate does not move them.
- Wake time and challenge choice are in `UserSettings` (SwiftData). The gate on/off switch and the blocklist are in `UserDefaults`.

**Morning gate.** `MorningGate.isLocked` is the single rule; anything that needs to know "is the challenge done" asks it. A challenge is logic in `Core/Challenges/` plus a screen in `Features/Gate/`. A new kind needs a `ChallengeKind` case, an entry in `ChallengeKind.available`, and a branch in the gate. There must always be a way past the gate ("Skip today"), and hardware challenges also fall back to math. Turning the gate on after the wake time calls `GateGrace` first, so it does not lock on the spot.

**App pauses.** No app can really be blocked. A pause starts from a Shortcuts automation the user sets up, which runs `PauseBeforeAppIntent`; it sets `PauseRequest` and `AppShell` opens the flow. Rules are in `Core/Pauses/`, screens in `Features/Pauses/`.

**Notifications.** `Reminders.refresh` rebuilds every local notification from what is stored. Call it after changing the wake time, the gate, planned weeks or reminder switches. It never asks for permission.

**Website blocking.** Uses Screen Time (`ManagedSettings`). The Family Controls entitlement is deliberately not in the project, since it could stop a device build from signing. Without it authorization fails and nothing is blocked. There is no background extension, so "Until challenge" only engages once the app is opened.

## Design rules

Tokens and components are in `DesignSystem/Onelife/` (`OL` colors, `TextStyle`, `Screen`, `PrimaryButton`, `Icon`). The app is light only. Type uses the fixed sizes from Figma. Icons and photos are asset exports from Figma. Copy is short and calm.

Screens show only what was recorded, with an empty state otherwise; sample content exists only in `Core/Debug/SampleData.swift`. "Time taken back" is an estimate, and the copy should not claim more than the app does. Sign-in, backup, payments and widgets do not exist.

## Agents

Project agents are in `.claude/agents/`. Work inline by default, since each agent starts without this conversation's context. Use one when it keeps noisy output out of context or gives an independent check:

| Situation | Agent |
|---|---|
| Build or run tests and only the failures matter | `build-runner` |
| Changes to permissions, camera, blocking, stored personal data, or before a push | `security-reviewer` |
| New or changed screens | `design-reviewer` |
| Changes to models, migrations, date math or grid drawing | `data-performance-reviewer` |
| Planning that depends on an Apple framework, entitlement or OS version | `platform-researcher` |

Run at most the reviewers whose area the change touches, in parallel. Skip them for typos, copy tweaks and docs.
