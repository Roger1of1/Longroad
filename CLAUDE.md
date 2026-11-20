# Longroad: Project Instructions for Claude

## Current owner instructions (14 October 2026)

- **This file is the single source of the working rules** (Roger, 22 October 2026: keep the rules in one place). CONTRIBUTING.md, docs/progress.md and handoffs point here instead of restating them; if anything disagrees, this file wins. The rules live on `main` (the work branch `claude/gifted-ride-wodtmy` merged into it on 26 and 28 October 2026); a work branch carries them forward and changes them only with Roger's say.
- Explain work to Roger in plain Chinese, using short sentences and concrete examples.
- Write team-facing deliverables and all GitHub-facing material in English: documentation, added code comments, commit messages, PR titles/descriptions, issues, comments, and agent instructions. This supersedes older Chinese-writing rules.
- Publish to GitHub only with Roger's explicit authorization for the action. Research, preparation, and local edits do not authorize pushes, PRs, issues, comments, or merges. Keep drafts local until publication is authorized. Do not infer standing merge permission from historical rulings.
- The 14 October request authorized publishing the state/energy research on `codex/state-energy-research-2026-10-14` (since merged and deleted). It did not authorize adopting its algorithms: Roger adopted LP1 and LP2 on 23 October 2026, and the rest stay proposals until he decides.
- 22 October 2026: Roger asked Claude to pursue the recommended next steps in parallel and accepted the proposal that Claude may push work branches (`claude/...`) without asking each time. Merging into `main` still requires his explicit approval for that action, after the Mac validation below.
- **Pricing baseline (Roger, 20 November 2026: "以后就拿这个作为基准不改了"; change it only with his say):** a three-tier paywall
  sold through StoreKit 2.
  - **Yearly:** $39.99 a year, selected by default, with a 14-day free trial that renews automatically. It is the main plan.
  - **Monthly:** $7.99 a month, no trial. It is there to make the yearly read as about five months.
  - **Lifetime:** $99.99, no trial, $59.99 as the early-bird price for the first three months after launch. It is for people who
    do not want a subscription.
  - It replaces the one-time unlock ($12.99 after a 14-day trial).
  - **Kept off the test builds** (Roger, 20 November 2026: "因为现在是测试服所以付费的姿势写在计划（code写了但是不并）等所有优化好能上线了再并"):
    - the plan is written down;
    - the code lives on branch `claude/pricing-storekit`;
    - it is not merged into the work branch until Roger says the app is ready to launch.
  - Details and what is still open: `docs/progress.md`, "Pricing baseline".

## Read first when resuming

0. **[Working with Roger](docs/working-with-roger.md):** how Roger likes to be answered and how work should be handed over, product taste in Roger's words, the Mac-round routine, and the 26 October 2026 move to a new Claude account. Read it at the start of every session; add to it when Roger states a new preference.
1. **New research handoff:** [State and Energy Algorithms](docs/plans/2026-10-14-state-energy-research-handoff.md). Roger requested scientific and industry research, comfortable presentation, and composable scenes. For release planning, start with its [prelaunch priorities and acceptance criteria](docs/plans/2026-10-14-state-energy-research-handoff.md#prelaunch-priorities-and-acceptance-criteria) (LP1-LP6). Read this before changing related algorithms or scene semantics. LP1–LP3 and the LP5 fix are in `main` (SceneEngine 3.8.0); LP4 and LP6 are designs awaiting Roger's decisions.
2. **[docs/progress.md](docs/progress.md):** current state, task results, active owner decisions, blockers, and next steps. Do not redo work marked in progress.
3. **[docs/architecture.md](docs/architecture.md):** layers, data flow, determinism, versioning, platform boundaries, and extension guidance.
4. **[CONTRIBUTING.md](CONTRIBUTING.md):** commits, preregistration, localization, privacy, and validation.
5. The [specification](docs/specs/2026-09-12-dual-wearable-health-app-design.md) remains the product source of truth. Phase 1-7 plans record implementation decisions and historical procedures. Research proposals are not adopted specification changes.
6. Before UI work, read [UI decisions](docs/specs/ui-design-decisions.md) (D-UI-1 through D-UI-16; D-UI-10 holds the implementation answers, D-UI-11 the app icon, D-UI-12 the 23 October UI refresh, D-UI-13 the 24 October art direction: the picture follows the illustrator's watercolor painting) and the [Field Notebook implementation plan](docs/plans/2026-10-10-ui-notebook-implementation.md). The Field Notebook UI is in `main` (merged 26 October 2026, cards on every screen since 28 October); the figure's animation (D-UI-16) is on `claude/animation`, handoff [figure-animation.md](docs/handoffs/figure-animation.md).

## Handoff discipline

- Use only GitHub account `Roger1of1` and repository `Roger1of1/Longroad`. Do not assume another account or organization.
- Update `docs/progress.md` with each completed commit, merge, replay, owner decision, or blocker, in the same commit as the corresponding work.
- For preregistered tasks, commit objectives, constraints, candidates, and tie rules before running replay. Do not change the grid after seeing results. Check interruption state before resuming.
- Use English commit messages with the existing type/scope convention, for example `docs(research): add state and energy algorithm handoff`. Reference actual existing decisions where applicable; do not invent ruling IDs.
- Work on a task branch. Merge into `main` only when explicitly authorized for that action and after required validation. Historical R-P7-I7 does not override the current publication rule.
- Before an authorized merge, run the full macOS tests, app/widget zero-warning builds, and UI tests on Roger's Mac.
- Engine output changes require version and fingerprint updates. Storage and encoding changes are additive. One exception, approved by Roger on 28 October 2026: the unused pre-launch schemas V1–V3 were removed, so schema V4 is the floor every later schema migrates from (`docs/architecture.md`, sections 5 and 6).
- Third-party packages, SDKs or precompiled dependencies only with Roger's approval of each one by name (owner decision, 18 November 2026, replacing the blanket ban of 8 October 2026). Record each approved SDK here with its purpose and privacy settings, and widen `ThirdPartyDependencyGuardTests` for it in the same commit that adds it, never before. Approved, not yet added:
  - **RevenueCat**: purchases and subscriptions, when Longroad moves to an annual subscription and paid acquisition. Only purchase events may leave the device; never health data.
  - **PostHog**: product analytics for later growth work ("vibe marketing", AI go-to-market). Usage events only (screens, steps, taps), never health values or state words; opt-in consent before anything is sent; session replay off; anonymous IDs; no autocapture of on-screen text.
  - Adding either changes the privacy policy (`docs/privacy-policy.md`), the App Store privacy label (no longer "Data Not Collected") and the privacy manifests; Washington's My Health My Data Act applies, so get a legal review before shipping them.

## Build and validation

- Fast suite: `swift test --no-parallel`. Before an authorized merge: `DV_SLOW_TESTS=1 swift test --no-parallel`. See README and CONTRIBUTING for the complete policy.
- Linux: `tools/linux-check/setup-swift.sh` installs Swift 6.2 from official image layers; `tools/linux-check/run.sh [--filter ...]` checks supported pure logic, the supported HealthKitSource subset, pure Ingestion files, and replay-lab tests. See architecture section 7 for boundaries.
- Before a Mac round that follows App, Widget, UI-test or Mac-only package changes, run `tools/linux-check/app-typecheck/run-all.sh`: it type-checks that code on Linux against stub SDKs (see its README for the limits).
- Storage, AppCore, AppPresentation, SceneRendering, WidgetCore, WhoopClient, InspectCore, App, Widget, and UI tests require macOS. Roughly 16 bitwise fingerprint tests are known Linux failures due to math-library rounding; investigate other failures.
- For macOS-only code that cannot be compiled in the current environment, review declarations carefully and record the limitation. Break complex literals and closures into explicitly typed steps to avoid compiler type-check timeouts.
- Official replay numbers come from macOS. Linux results are previews in `docs/replay-previews-linux.md`.
- Full macOS close-out runs on Roger's Mac because hosted macOS Actions runners have been unavailable since 2 October 2026 (B6):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

- `--rebase`: a result commit whose push was refused stays on the Mac, and a plain `git pull` then stops on "divergent branches"; the script itself also replays and pushes such a commit before it starts.
- Name the branch in the command you give Roger. The script validates the checked-out branch (or `LONGROAD_BRANCH`), refuses `main`, and after its own pull runs the branch's copy of itself. Omit `--skip-replay` when replay is required. A full round takes roughly 40 minutes; use it for merge close-out and preregistered selection rather than every documentation edit.
- When authorized to publish validation results, commit summaries, failures, errors/warnings, and UI screenshots under `docs/ui-screenshots/` to the appropriate work branch.
