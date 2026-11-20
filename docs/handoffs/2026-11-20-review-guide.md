# Review guide: `claude/sleepy-meitner-fcf9up` on 20 November 2026

Roger asked for everything to be on GitHub so another team can review it. This page is the way in. The working rules are in
[CLAUDE.md](../../CLAUDE.md); the current state, owner decisions and blockers are in [docs/progress.md](../progress.md).

## What to review

- **Branch:** `claude/sleepy-meitner-fcf9up`. It holds all of the work: no other local branch, worktree or stash has commits
  that are not on it. `claude/v3-figure-frames` holds the drawn-frames kit and its comparison page (the matting tools the
  widget frames came from).
- **Base:** `main` at `515231d2` (Roger1of1/Longroad#6, merged 13 November 2026). The branch is about 200 commits ahead. None
  of it is in `main`. Merging needs Roger's explicit approval and a full Mac round first (CLAUDE.md, "Build and validation").
- **Latest validation:** the Mac close-out at `6bb6a21b` was green, recorded in `1e05265c`:
  - 5,339 package tests passed;
  - Debug, Release, Internal and Beta builds with 0 warnings;
  - the release harness clean.

  That round ran without `--ui-tests` and `--slow`. The last full UI suite ran before product v3 was merged. On the merged line, only
  the 13 UI tests that product v3 touched were rerun after the fixes: 0 failures (`a61dff68`, at `83188523`).
  The full UI suite and the slow tests are owed before a merge.

## The areas, newest first

| Area | Where | What to look at |
| --- | --- | --- |
| Drawn-figure Home Screen widget (D-UI-21; Internal and Beta builds only) | `Widget/DrawnFigure/`, `Sources/WidgetCore/DrawnFigureLoops.swift`, `tools/widget-bake/` (`drawn_bake.py`, `lanes.py`), `tools/widget-sim-check/` | Animation by the timer-font technique (`Text(.timer)` with custom SVG fonts), used off-label; [widget animation plan](../plans/2026-11-02-widget-animation-plan.md) covers the App Review risk. The sequences now play on "relay lanes" at 10 fps (`7b4ff08d`, progress "The flicker on the phone: relay lanes"), meant to survive any timer up to 100 ms late. That is proven only by simulation (`lanes.simulate_sequence`) and the simulator. Roger's phone (TestFlight 1980.2) has not confirmed it yet. Sequence A draws 300 timer Texts, more than the 180 proven on a phone. Memory has not been measured on a device |
| Keeping the prototype out of Release | `project.yml` (`EXCLUDED_SOURCE_FILE_NAMES`), `tools/check-release-harness.sh`, `Tests/VitalsCoreTests/BuildVariantGuardTests.swift` | The Release binary must carry no `LRDrawn` font, table or needle; the harness checks every close-out |
| Where the frames came from | `Widget/DrawnFigure/PROVENANCE.md`, `tools/widget-bake/drawn-frames/`, `tools/widget-bake/drawn-sequences/`, `tools/widget-bake/generation/` (the generation scripts, committed for provenance) | AI-generated frames (Google Veo 3.1 on Replicate) from the illustrator's originals, with her agreement (D-UI-21) |
| The figure's actions as animation | `Sources/SceneRendering/` (3.24.0), `examples/character-parts-lab/`, research `2026-11-14-action-pruning.md` | Action packs by age, energy and recovery; cloth, the cane and readers; the seat's lowering and rise. Roger parked the in-app run ("姿势还是太猥琐了") |
| Product v3: the scene as Home, the Notebook hub, metric pages | `App/`, `Sources/AppPresentation/`, D-UI-19 and D-UI-20 in [UI decisions](../specs/ui-design-decisions.md) | Merged into this branch on 17 November 2026; its 5 UI-test failures fixed in `83188523` and rerun green (`a61dff68`) |
| Rules | CLAUDE.md (third-party SDKs only by Roger's approval of each by name; RevenueCat and PostHog approved, not added) | Neither SDK is in the code. Adding one needs privacy policy, App Store label and manifest changes and a legal review first |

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
  - [backend and prediction improvements](../research/2026-11-01-backend-prediction-improvements.md), 1 November. Many of its items have since been done; progress.md says which.
