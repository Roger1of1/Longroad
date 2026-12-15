# Contributing conventions

For the people and agents who work in this repository. The product and the architecture: [README](README.md) and [docs/architecture.md](docs/architecture.md); the current state: [docs/progress.md](docs/progress.md).

This guide was in Chinese until 14 December 2026. Older documents, the preregistrations among them, cite its sections by their
former titles: 分支与合入 (Branches and merges), 提交 (Commits), 裁定与预注册 (Rulings and preregistration), 引擎与契约 (Engines and
contracts), 本地化 (Localization), 隐私 (Privacy), 测试 (Testing), 验证 (Validation).

## Branches and merges

- There is one GitHub account, `Roger1of1`, and one repository, `Roger1of1/Longroad`.
- Develop on a work branch (`claude/...`), never on `main`. `tools/mac-close-out.sh` validates the checked-out branch (or `LONGROAD_BRANCH`) and refuses `main`.
- Publication, push and merge authorization, and the validation required before a merge into `main`: see [CLAUDE.md](CLAUDE.md) (the single source of working rules).
- Do not rebase or force-push a branch that has been pushed.

## Commits

- Language rules (English for team- and GitHub-facing material, plain Chinese explanations for Roger): see [CLAUDE.md](CLAUDE.md).
  - Keep the existing type/scope convention: `feat(<scope>): ...`, `fix(<scope>): ...`, `test(<scope>): ...`, `refactor(<scope>): ...`, `chore(<scope>): ...`, `docs(<scope>): ...`.
  - For an explicitly authorized merge, use `merge: ...` in English.
- With each completed step (a commit, a merge, a finished replay, an owner ruling, a blocker found), the state and the next steps in `docs/progress.md` go in the **same commit** as that step's code.
- No personal health data, tokens or keys in a commit (WHOOP credentials live only in the Keychain; `.gitignore` keeps out `whoop_probe.py`'s tokens and logs).

## Rulings and preregistration

- **Rulings** are numbered: `R-P<phase>-…` (a plan's ruling table), `R-F…` (field checks), `D-UI-…` (final UI decisions). Code comments cite the number and do not repeat the reasoning. Record a new ruling in a plan's ruling table or in
  section 3 of `docs/progress.md` first, then write the code.
- **Preregistration** (section 6.2 of the [phase 7 plan](docs/plans/2026-09-25-phase7-algorithms-and-data.md)): for any parameter that can trigger a push or a notification (the acute, confirmation and long-term layers,
  and the behaviour layer's weekly report), commit the objective, the constraints, the candidate grid and the tie rule first, then run it in the replay lab. Do not change the grid after seeing results; to change it, preregister again with a new seed.
  Parameters that only affect the picture (slope tiers, band widths, styles, copy) may take a literature value or be set after one round on a tuning seed; write down the basis, and still run the holdout seed to confirm (R-P7-I22 ⑤).
- Templates (1 November 2026): [replay preregistration](docs/plans/templates/replay-preregistration.md), whose evaluation-design
  section (Nestor et al. 2023's four criteria and the null set, EV-5) is required for any alert layer, and
  [validation targets](docs/plans/templates/validation-targets.md) for a readiness signal (EV-4).
- Preview replay on Linux first ([docs/replay-previews-linux.md](docs/replay-previews-linux.md), unofficial); official numbers run on macOS and go into
  [docs/replay-results.md](docs/replay-results.md) (the CLI replaces it section by section by its markers; each section starts with its command).

## Engines and contracts

- When an engine's output changes, bump that package's version (`ModelEngine.version` and the like), update the bitwise fingerprint tests, and give the reason for the bump in the commit message.
- Every version bump (an engine, a shadow candidate, an analysis or a record version) adds one line, in the same commit, to the
  "Changed outputs" list of the current entry in [CHANGELOG.md](CHANGELOG.md): the old and new version, what output changed and why,
  which fingerprint or golden tests moved, and whether replay numbers move (TS-5; the convention is at the top of that file).
- Storage and encoding contracts are append-only: `FeatureKey` appends at the end, a missing key in an event detail's JSON decodes the old way, key names such as `lnRMSSD` do not change; the replay lab's random stream numbers are append-only.
- The computation packages (ModelEngine, AgeEngine, SceneEngine, ActionEngine, Experiment, FocusSession, Insights, FigureRig) do not read the clock, do not use the system's random source,
  and do not import SwiftData / HealthKit / os; times and seeds come in as parameters.
- A new dependency goes in `Package.swift` with a one-line reason beside it; for a pure-logic package, also update `tools/linux-check/Package.swift.linux`. Third-party packages, SDKs or precompiled binaries
  only with Roger's approval of each one by name (owner decision, 18 November 2026, replacing the blanket ban of 8 October 2026; `ThirdPartyDependencyGuardTests` is widened in the same commit that adds one). The approved ones are listed in [CLAUDE.md](CLAUDE.md), "Handoff discipline". The only third-party assets in the app and the widget are the Field Notebook's four fonts (SIL OFL 1.1, D-UI-9):
  they are data, not code, bundled unchanged with their full licence text, and `NotebookFontTests` guards them. Exception: the standalone example `examples/widget-animation-mvp/`
  (not in `Package.swift` or `project.yml`, never linked into the app or widget) adapts MIT-licensed code from WidgetAnimation and
  Custom-Widgets, with the notices in its `Licenses/` folder; `ThirdPartyDependencyGuardTests` also refuses precompiled binaries there.

## Localization

English first, Simplified Chinese second. Two sets of strings, one language:

- **Backend sentences** (actions, notifications, session sentences, the Methods pages' body text, the scene vocabulary, the widget sentences): the bilingual `VitalsCore.LocalizedCopy` catalog, rendered by the services according to `AppLanguage.current`.
- **View strings**: the string catalog `Shared/Localizable.xcstrings` (shared by the app and the widget), always with semantic keys, prefixed by area: `common.` `root.` `onboarding.`
  `paywall.` `locked.` `settings.` `scene.` `focus.` `landing.` `widget.` `methods.`, and for the readouts and the detail pages `home.` `detail.`; interpolation is written
  `Text("paywall.price \(price)")`, catalog key `paywall.price %@`. A new prefix is added in four places at once: `PREFIXES` in `tools/strings.py`, `StringCatalogFile.prefixes`,
  this section, and section 11.8 of the specification (`UIStringCatalogTests.toolListsMatchGuards` checks the first two).
- **English is always sentence case** (D-UI-10 item 18): only the first word of a sentence and proper nouns are capitalized (Longroad, WHOOP, Apple Watch, Apple Health, App Store, iPhone, weekdays, months…);
  a button or toggle named in a sentence is written as its label ("tap Start free trial"). Exceptions: the English sentence keys and Siri phrases of App Intents, `InfoPlist.xcstrings`, and widget names in the widget gallery
  follow Apple's title case. Stamps, small notes and pencil notes also start with a capital ("Connected", "Page 3"); an English value may start with a lowercase letter only if it is a unit following a number (an explicit list),
  a value that starts with a placeholder, or iPhone. `UIStringCatalogTests.englishValuesStartUppercase` and `tools/strings.py check` apply the same rule; a new unit key is added to both lists.
- **Numbers**: `scene.` `focus.` `landing.` `widget.` `onboarding.tour.` allow no digits except in placeholders; `home.` `detail.` `paywall.` `locked.` may hold numbers, but always through a placeholder
  (constants come from the engines' constants, never hard-coded). In the readouts only `detail.source.*` may name WHOOP (source-neutral; `ReadoutCatalogTests`).
- Change the catalog only through `tools/strings.py` (`add` / `remove` / `format` / `check`); catalogs from parallel branches merge through a merge driver, configured once per clone:
  `git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"`.
- The guard tests (`UIStringCatalogTests`, `XcodeCatalogTests`, and by area `OnboardingCatalogTests`, `PaywallCatalogTests`, `ReadoutCatalogTests`):
  both languages complete, placeholders paired, no dead keys, no banned words, every localized literal in the source is a semantic key, and no Chinese in interface literals (except the debug pages, comments, `#Preview` and logs).

## Privacy

- Adding a HealthKit read: add an item to `HealthReadItem` (audience, the purpose text in both languages) → section 4 of the specification → both copies of the privacy policy, word for word (`PrivacyPolicyContent` and
  [docs/privacy-policy.md](docs/privacy-policy.md), compared by `PrivacyPolicyContentTests`) → add an item to the field validation list.
- Logs follow the privacy levels (R-P5-B17); a diagnostics report is shared only by the person, after they open its preview.
- Personal health information does not go into iCloud (the store is excluded from backups; the only backup is the encrypted export the person makes).

## Testing

- `swift test --no-parallel` (the fast suite); before a merge, `DV_SLOW_TESTS=1 swift test --no-parallel`. Write a reduced version of a slow test, and tag the full version `.slowGate`.
- Tests that only compile on the Mac: split long combinations of literals and closures into small explicitly typed steps first (a type-check timeout stops the whole test target from compiling).
- The same holds for code that also builds on Linux: the Mac's type checker is the slower one (the round on `78226561` stopped on a
  chained `map`/`reduce` that Linux compiled). Since 12 November 2026 `run.sh` and `app-typecheck/run-all.sh` fail on any expression
  over 2 s or function body over 6 s of Linux type-checking (`tools/linux-check/typecheck-time.py`); fix a reported line with a
  typed `let` per step or a plain loop, changing no behaviour.
- Known Swift Testing pitfalls:
  - In `#expect(a == 7 * 3_600)`, a right-hand side made only of integer literals is computed as `Int`, and comparing it with a `Double` on the left is always false: write `7.0 * 3_600`.
  - Inside `#expect`, comparing an optional with an integer literal goes through `AnyHashable` and fails even when the values are equal: unwrap first or use the same type.
  - Inside `#expect`, a key path cannot be used as a predicate (`allSatisfy(\.x)`); the macro expansion reports "call can throw": use a closure or compute the result first.
- Before deleting an `import`, search the whole file for the symbols it provides: `os` is not only `Logger` but also `OSAllocatedUnfairLock` and `OSSignposter` (the eleventh round, 9 October 2026: an "unused"
  `import os` was deleted; the HealthKit file is skipped on Linux, so nothing caught it there, and on the Mac the whole build stopped in HealthKitSource).
- UI: a new screen needs an `AccessibilityID`, a stop in the screenshot tour (`ScreenshotTourTests`) and an accessibility audit case; the audit's rules and exemptions are in the type comment of `AccessibilityAuditTests`.

## Validation

| Where | How to run | When |
|---|---|---|
| Anywhere off the Mac (a cloud session) | `tools/check.sh` (about 4 minutes); `tools/check.sh --full` (about 45: with the Swift package and the app's type-check) | Before every push (6 December 2026): the repository's hygiene (`tools/repo-check`: conflict markers, broken links, secrets, files over 5 MiB, Python the Mac's 3.9 cannot run), the string catalog, the generated files (icons, the figure's art and clips, the drawn Home), the Python tools' tests on the pinned imaging versions and on Python 3.9; it makes its pinned environments itself. `--full` before a Mac round that follows Swift, App or Widget changes. Ends with a table and what the unpushed commits add to the history |
| Cloud (Linux) | `tools/linux-check/setup-swift.sh` once, then `tools/linux-check/run.sh [--filter …]` | Before every commit; since TS-4 (1 November 2026) fully green expected, every failure counts (fingerprints carry a glibc value beside the macOS one, `docs/architecture.md` sections 6 and 7); since 12 November 2026 slow type-checks fail it too (`typecheck-time.py`, about 1.5 minutes after the build; `LINUX_CHECK_TYPECHECK_TIME=0` skips them for a quick filtered run, never before a Mac round) |
| Cloud (Linux), stub SDKs | `tools/linux-check/app-typecheck/run-all.sh` (about 15 minutes on 4 cores) | Before a Mac round that follows App, Widget, UI-test or Mac-only package changes (`CLAUDE.md`): compile errors, warnings and slow type-checks in the code only the Mac builds ([its README](tools/linux-check/app-typecheck/README.md)) |
| The owner's Mac | `cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow` | Before a merge into `main`, and when selecting parameters under a preregistration (drop `--skip-replay` when replay is needed) |
| GitHub Actions | `.github/workflows/macos-verify.yml`, manual trigger only | Fallback: macOS runners have been unavailable since 2 October 2026 (blocker B6) |
| GitHub Actions (Ubuntu) | `.github/workflows/figure-linux.yml`: FigureRig and SceneEngine tests (`tools/figure-rig/ci-tests.sh`), `node tools/test_player.js`, `intake.py --check`, `app-probe/run.sh check` | On a push to the work branch or `main` that touches the figure, a fork's pull request, or by hand on any branch; the app probe only on a push to `main` and by hand (5 December 2026, to stay within the free Actions minutes: a lane, and the work branch before a figure push, runs the three steps itself; the probe about 23 minutes in a cloud session since its seam check was made faster that night) |
| GitHub Actions (Ubuntu) | `.github/workflows/tools-linux.yml`: `tools/strings.py check` and `tools/linux-check/python-tests.sh` (job `tools`); `tools/linux-check/run.sh` (job `logic`) | `tools`: on a push to the work branch or `main` that touches what it checks (a lane runs `python-tests.sh` and `strings.py check` itself); `logic`: on a pull request ready for review, or by hand (5 December 2026) |
| GitHub Actions (Ubuntu) | `.github/workflows/repo-check.yml`: `tools/repo-check/repo_check.py` | On every push to the work branch or `main`, whatever it touches, and a pull request ready for review (6 December 2026; about 10 seconds) |

The Mac's results go back to the work branch as one commit: the test summary, the failing lines, and compile errors and warnings in the commit message; the screenshots in `docs/ui-screenshots/`.
Details: [tools/README.md](tools/README.md).
