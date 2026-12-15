# Longroad: Project Instructions for Claude

## Current owner instructions (since 14 October 2026; last changed on the evening of 19 November 2026, Seattle)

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

The full index of documents is [docs/README.md](docs/README.md). Read these, in this order:

0. **[Working with Roger](docs/working-with-roger.md):** how Roger likes to be answered and how work should be handed over, product taste in Roger's words, the Mac-round routine (the T7 build cache), and the 26 October 2026 move to a new Claude account. Read it at the start of every session; add to it when Roger states a new preference.
1. **[docs/progress.md](docs/progress.md):** the current state on one page: the work branch and `main`, the latest TestFlight build and checks, the owner's to-dos, active owner decisions (the "Pricing baseline" among them), blockers and next steps, then the last two weeks' entries. Older entries are in `docs/history/`, moved verbatim: [21 to 30 November 2026](docs/history/progress-2026-11-21-to-2026-11-30.md), [6 to 20 November 2026](docs/history/progress-2026-11-06-to-2026-11-20.md) and [before 6 November 2026](docs/history/progress-before-2026-11-06.md). Do not redo work marked in progress.
2. **[The review guide](docs/handoffs/2026-11-20-review-guide.md):** the way in to the work branch `claude/sleepy-meitner-fcf9up` (about 200 commits ahead of `main` when the guide was written, more than 500 by December 2026): its areas, the validation still owed before a merge, the branches not merged into it. The outside review of 19 November 2026 and what was done about each item: `docs/reviews/2026-11-20-fixes-*.md`.
3. **[Builds](docs/release/builds.md):** every upload to App Store Connect, one row each. A new build number must be above the last row's (`tools/generate-project.sh` reads its floor).
4. **[docs/architecture.md](docs/architecture.md):** layers, data flow, determinism, versioning, platform boundaries, and extension guidance.
5. **[CONTRIBUTING.md](CONTRIBUTING.md):** commits, preregistration, localization, privacy, and validation.
6. The [specification](docs/specs/2026-09-12-dual-wearable-health-app-design.md) remains the product source of truth. Phase 1-7 plans record implementation decisions and historical procedures. Research proposals are not adopted specification changes.
7. **Product v3** ([plan](docs/plans/2026-11-13-product-v3.md); D-UI-19 and D-UI-20): the scene as Home and the Notebook hub underneath, the metric pages, the calm figure. Merged into the work branch on 17 November 2026. The Notebook and the metric pages are in every build, the public one included (Roger, the evening of 19 November 2026: the Notebook is for everyone); only the scene Home is limited to the Internal and Beta builds (their only Home since 23 November 2026, when the Settings row back to the classic Home was removed; DEBUG builds choose with `-DVHome scene|classic`); Release always draws the classic Home.
8. Before UI work, read [UI decisions](docs/specs/ui-design-decisions.md) (D-UI-1 through D-UI-24; D-UI-10 holds the implementation answers, D-UI-11 the app icon, D-UI-13 the art direction: the picture follows the illustrator's watercolor painting, D-UI-16 the figure's walk, D-UI-18 art direction v2, D-UI-21 the figure as drawn frames, with AI-made imagery allowed for the figure's animation only, D-UI-22 no secondary text the layout already says, D-UI-23 the scene Home's figure from the drawn frames and no notes over its picture, D-UI-24 the four kinds of slope) and the [Field Notebook implementation plan](docs/plans/2026-10-10-ui-notebook-implementation.md). The Field Notebook UI is in `main` (26 October 2026, cards on every screen since 28 October); the figure's animation (D-UI-16) is in `main` too (`claude/animation` merged): handoffs [figure-animation.md](docs/handoffs/figure-animation.md), [characters.md](docs/handoffs/characters.md) and [prompt-to-motion.md](docs/handoffs/prompt-to-motion.md); the action pruning by age and energy is [research/2026-11-14-action-pruning.md](docs/research/2026-11-14-action-pruning.md); the drawn frames are planned in [plans/2026-11-16-figure-drawn-frames-plan.md](docs/plans/2026-11-16-figure-drawn-frames-plan.md), and drawn on the scene Home as [handoffs/drawn-home.md](docs/handoffs/drawn-home.md) describes.
9. **The drawn-figure Home Screen widget** (Internal and Beta builds only, D-UI-21): [handoffs/widget-animation.md](docs/handoffs/widget-animation.md), how the timer-font animation works now, its files, bake, checks and known limits.
10. **Pricing and subscriptions:** the "Pricing baseline" above is fixed; the [subscription and analytics plan](docs/plans/2026-11-20-subscription-analytics-plan.md) (a proposal with decisions for Roger) and the [pricing research](docs/research/2026-11-20-subscription-pricing-decisions.md) sit behind it.
11. **The state and energy research handoff:** [State and Energy Algorithms](docs/plans/2026-10-14-state-energy-research-handoff.md). For release planning, start with its [prelaunch priorities and acceptance criteria](docs/plans/2026-10-14-state-energy-research-handoff.md#prelaunch-priorities-and-acceptance-criteria) (LP1-LP6). Read this before changing related algorithms or scene semantics. LP1–LP3 and the LP5 fix are in `main` (SceneEngine 3.8.0), LP4 Steps A–C too (Step C, the spirit from current energy, on 10 November 2026 with Roger's go); LP6 is a protocol awaiting Roger's decision.

## Handoff discipline

- Use only GitHub account `Roger1of1` and repository `Roger1of1/Longroad`. Do not assume another account or organization.
- Update `docs/progress.md` with each completed commit, merge, replay, owner decision, or blocker, in the same commit as the corresponding work.
- For preregistered tasks, commit objectives, constraints, candidates, and tie rules before running replay. Do not change the grid after seeing results. Check interruption state before resuming.
- **Dates and times are Seattle time** (Pacific: PST, UTC−8; PDT, UTC−7), in prose and in what is said to Roger, because Roger lives there (working-with-roger.md, "Times in Seattle time, always"). Tools, git and logs speak UTC: convert before writing, and name the zone whenever a time is given in another one ("05:20 UTC"). A file name that carries a date (`docs/plans/2026-11-20-…`) may use the UTC date of the day it was created; when that differs from the Seattle date, the document's first lines say so. The pricing baseline, the subscription plan and the review guide were written on the evening of 19 November 2026 in Seattle and are dated 20 November (UTC); the dates stay, because other documents cite them. Example: `main`'s merge of #6 was at 23:10 on 13 November 2026 in Seattle (07:10 UTC on 14 November).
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
- Storage, AppCore, AppPresentation, SceneRendering, WidgetCore, WhoopClient, InspectCore, App, Widget, and UI tests require macOS. On Linux every failure counts: since TS-4 (1 November 2026) the bitwise fingerprint tests carry a glibc value beside the macOS one, so the run is expected to be fully green (architecture section 7).
- For macOS-only code that cannot be compiled in the current environment, review declarations carefully and record the limitation. Break complex literals and closures into explicitly typed steps to avoid compiler type-check timeouts.
- Official replay numbers come from macOS. Linux results are previews in `docs/replay-previews-linux.md`.
- Full macOS close-out runs on Roger's Mac because hosted macOS Actions runners have been unavailable since 2 October 2026 (B6):

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

- The two variables put the round's build cache and logs on the "Longroad Build" volume, a disk image on Roger's T7, because the Mac's own disk is nearly full (working-with-roger.md, "The build cache lives on Roger's T7"). Since 19 November 2026 `tools/mac-close-out.sh` mounts that image when the T7 is connected and uses the volume by default when the variables are not set; variables set by hand still win. Give the other Mac scripts the same prefix: `tools/testflight-upload.sh` reads `LONGROAD_LOG_ROOT`, `tools/widget-sim-check.sh` reads `LONGROAD_DERIVED_DATA`.

- `--rebase`: a result commit whose push was refused stays on the Mac, and a plain `git pull` then stops on "divergent branches"; the script itself also replays and pushes such a commit before it starts.
- Name the branch in the command you give Roger. The script validates the checked-out branch (or `LONGROAD_BRANCH`), refuses `main`, and after its own pull runs the branch's copy of itself. Omit `--skip-replay` when replay is required. A full round with `--ui-tests --slow` takes about two and a half hours (the rounds of 1 and 6 December 2026); use it for merge close-out and preregistered selection rather than every documentation edit.
- When authorized to publish validation results, commit summaries, failures, errors/warnings, and UI screenshots under `docs/ui-screenshots/` to the appropriate work branch.
