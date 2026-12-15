# Review guide: `claude/sleepy-meitner-fcf9up` on 20 November 2026

**Status, 14 December 2026.** This guide is a snapshot of 20 November 2026. Since then the branch has grown from about 200 to
more than 500 commits ahead of `main`. It does not cover the UI plan (21–24 November 2026), the drawn scene Home (D-UI-23,
1 December 2026), the four slopes (D-UI-24) or the widget's weather and idle moves. The present state, the latest checks and
the list of branches are in [docs/progress.md](../progress.md). The progress entries this guide cites by title are now in
[docs/history/progress-2026-11-06-to-2026-11-20.md](../history/progress-2026-11-06-to-2026-11-20.md) (entries of 6 to
20 November 2026) and [docs/history/progress-before-2026-11-06.md](../history/progress-before-2026-11-06.md) (older ones).

Roger asked for everything to be on GitHub so another team can review it. This page is the way in. The working rules are in
[CLAUDE.md](../../CLAUDE.md); the current state, owner decisions and blockers are in [docs/progress.md](../progress.md).

## What to review

- **Branch:** `claude/sleepy-meitner-fcf9up`. It holds all of the work but for the seven branches listed under "Branches not
  merged into the work branch" below: no local branch, worktree or stash has other commits that are not on it.
- **Base:** `main` at `515231d2` (Roger1of1/Longroad#6, merged at 23:10 on 13 November 2026, Seattle time; 07:10 UTC on 14
  November). The branch is about 200 commits ahead. None of it is in `main`. Merging needs Roger's explicit approval and a full
  Mac round first (CLAUDE.md, "Build and validation"). Roger approved on 19 November 2026 a draft pull request `main` ←
  `claude/sleepy-meitner-fcf9up` for the outside team's line-by-line comments (review D-15); a draft is not a merge.
- **Dates** in this page are Seattle dates (CLAUDE.md, "Dates and times"); its file name carries the UTC date it was written
  (the evening of 19 November in Seattle).
- **Latest validation:** the Mac close-out at `6bb6a21b` was green, recorded in `1e05265c`:
  - 5,339 package tests passed;
  - Debug, Release, Internal and Beta builds with 0 warnings;
  - the release harness clean.

  That round ran without `--ui-tests` and `--slow`. The last full UI suite ran before product v3 was merged. On the merged line, only
  the 13 UI tests that product v3 touched were rerun after the fixes: 0 failures (`a61dff68`, at `83188523`).
  The full UI suite and the slow tests are owed before a merge (review D-3). That round is planned for the night of 19 November
  2026 (Seattle); its result commit, `Mac validation results`, lands on this branch.
- **The outside review** of 19 November 2026 (179 items against `0fd5c496`) and what was done about each: `docs/reviews/2026-11-20-fixes-*.md`,
  one note per lane, and progress.md's "Owner decisions" and "Owner to-dos".

## The areas, newest first

| Area | Where | What to look at |
| --- | --- | --- |
| Drawn-figure Home Screen widget (D-UI-21; Internal and Beta builds only) | `Widget/DrawnFigure/`, `Sources/WidgetCore/DrawnFigureLoops.swift`, `tools/widget-bake/` (`drawn_bake.py`, `lanes.py`), `tools/widget-sim-check/` | How it works now: [widget-animation.md](widget-animation.md). Animation by the timer-font technique (`Text(.timer)` with custom SVG fonts), used off-label; [widget animation plan](../plans/2026-11-02-widget-animation-plan.md) covers the App Review risk. The sequences now play on "relay lanes" at 10 fps (`7b4ff08d`, [progress, 6 to 20 November 2026](../history/progress-2026-11-06-to-2026-11-20.md), "The flicker on the phone: relay lanes"), meant to survive any timer up to 100 ms late. That is proven only by simulation (`lanes.simulate_sequence`) and the simulator. Roger's phone (TestFlight 1980.2) has not confirmed it yet. Sequence A draws 300 timer Texts, more than the 180 proven on a phone. Memory has not been measured on a device |
| Keeping the prototype out of Release | `project.yml` (`EXCLUDED_SOURCE_FILE_NAMES`), `tools/check-release-harness.sh`, `Tests/VitalsCoreTests/BuildVariantGuardTests.swift` | The Release binary must carry no `LRDrawn` font, table or needle; the harness checks every close-out |
| Where the frames came from | `Widget/DrawnFigure/PROVENANCE.md`, `tools/widget-bake/drawn-frames/`, `tools/widget-bake/drawn-sequences/`, `tools/widget-bake/generation/` (the generation scripts, committed for provenance) | AI-generated frames (Google Veo 3.1 on Replicate) from the illustrator's originals, with her agreement (D-UI-21) |
| The figure's actions as animation | `Sources/SceneRendering/` (3.24.0), `examples/character-parts-lab/`, research `2026-11-14-action-pruning.md` | Action packs by age, energy and recovery; cloth, the cane and readers; the seat's lowering and rise. Roger parked the in-app run ("姿势还是太猥琐了") |
| Product v3: the scene as Home, the Notebook hub, metric pages | `App/`, `Sources/AppPresentation/`, D-UI-19 and D-UI-20 in [UI decisions](../specs/ui-design-decisions.md) | Merged into this branch on 17 November 2026; its 5 UI-test failures fixed in `83188523` and rerun green (`a61dff68`) |
| Rules | CLAUDE.md (third-party SDKs only by Roger's approval of each by name; RevenueCat and PostHog approved, not added) | Neither SDK is in the code. Adding one needs privacy policy, App Store label and manifest changes and a legal review first |

## Branches not merged into the work branch

Checked on 19 November 2026 (Seattle) against `origin`: 62 branches, of which these 7 have commits that the work branch does not.

| Branch | Last commit | What it is |
| --- | --- | --- |
| `claude/v3-frames-kit` | 16 November | The generation kit for the figure's drawn frames (`tools/figure-frames/kit/`), one commit. Contained in `claude/v3-frames-proto` |
| `claude/v3-frames-proto` | 16 November | The kit, plus ingest, rulers, a blue-key matte (`tools/figure-frames/ingest/matte.py`, which the widget's stills were matted with: `Widget/DrawnFigure/PROVENANCE.md`) and the drawn-frames comparison page. Contained in `claude/v3-figure-frames` |
| `claude/v3-figure-frames` | 16 November | The above, merged, and the drawn-frames prototype page from the nine real key drawings, pose to pose. Contained in `claude/v3-figure-frames-app` |
| `claude/v3-figure-frames-app` | 16 November | The above, plus the drawn frames' bank, schedule and packer in FigureRig (`tools/figure-frames/pack/`), the drawn figure on Home behind a beta switch (D-UI-21), and the app handoff in `docs/plans/`. The in-app drawn figure was not taken further: the widget prototype came instead |
| `claude/v3-frames-ops` | 16 November | The operations log (`ops/`) of driving Dreamina for the frames: inbox 04-06, stopped when the service flagged the account and refused generations. A record only |
| `claude/aesthetic-figure-wip` | 10 November | A safety snapshot of the figure lane's worktree ("may not build"). Superseded: its base is in the work branch, and the finished lane, `claude/aesthetic-figure`, was merged |
| `claude/aesthetic-picture-wip` | 10 November | The same for the picture lane; superseded by `claude/aesthetic-picture`, merged |

The four drawn-frames branches form one line (each contains the one before); `claude/v3-figure-frames-app` is its head, so
keeping that one keeps the line. The 53 branches already fully merged into the work branch (everything else but `main`):
Roger approved deleting them on 19 November 2026 (review D-18). Deleting one of the seven above needs his say for that branch.

## Known limits and open items

- **Linux:** WidgetCore, Storage, AppCore, SceneRendering and the app do not build on Linux. About 16 fingerprint tests fail
  there from math-library rounding (CLAUDE.md).
- **Toolchain:** the Mac builds with Xcode 26.3 (iOS 26.2 SDK). App Store Connect warns that from April 2027 uploads need the
  iOS 27 SDK. Xcode Cloud already builds and tests on Xcode 27.1.
- **Builds:** every TestFlight upload is listed in [docs/release/builds.md](../release/builds.md).
- **Not in the repository on purpose:**
  - the Replicate API token, the App Store Connect key and the WHOOP credentials;
  - Roger's phone logs (only summaries go in progress.md);
  - his personal files.
- **Other research for context:**
  - [idle animation for a glanceable pet](../research/2026-11-17-idle-animation-glanceable-pet.md), 17 November;
  - [backend and prediction improvements](../research/2026-11-01-backend-and-prediction-research.md), 1 November. Many of its items have since been done; progress.md says which.
