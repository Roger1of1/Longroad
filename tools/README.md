# tools

This guide was partly in Chinese until 14 December 2026. Older documents and code comments cite three of its sections by their
former titles: "Mac 上的验证" (Mac validation), "云端 Linux 自查" (Linux self-check in the cloud) and "真实数据核对" (Real-data
check).

| Script | What it is for | Where it runs |
|---|---|---|
| [generate-project.sh](generate-project.sh) | Generates `Longroad.xcodeproj` from `project.yml` (xcodegen), with `VERSION`, `DEVELOPMENT_TEAM` and the build number: `LONGROAD_BUILD_NUMBER`, else Xcode Cloud's `CI_BUILD_NUMBER`, else the commit count in a full clone (a shallow clone is refused); a number at or below the last upload ([docs/release/builds.md](../docs/release/builds.md)) is a warning, and an error with `LONGROAD_REQUIRE_UPLOADABLE=1` | Mac |
| [testflight-upload.sh](testflight-upload.sh) | Archives a shipping scheme (default `Longroad Beta`) into `~/Library/Developer/Xcode/Archives/` (the Organizer lists it), runs the release harness check on the archived app, and uploads it to TestFlight with an App Store Connect API key on the Mac (`~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8`, IDs from the environment or `~/.config/longroad/asc.env`) and [release/ExportOptions-testflight.plist](release/ExportOptions-testflight.plist); without a key it stops after the archive with the Organizer's steps. Prints the row for `docs/release/builds.md` | Mac |
| [mac-close-out.sh](mac-close-out.sh) | The Mac round in one go: compile first (the package with its tests, the app for the iOS Simulator; a failure stops the round), tests, the shipping builds and the release harness check, UI tests and screenshots, the optional final replay; the results go back to the work branch as one commit, the logs to `/Volumes/Longroad Build/close-out-logs/` when the T7's "Longroad Build" volume is mounted or can be mounted, else `~/longroad-close-out-logs/` ([below](#mac-validation)) | Mac |
| [swift-test-triage.sh](swift-test-triage.sh) | Crash triage for `swift test`: the tests that started and never finished, the signal, the newest test-process crash report, and every test target re-run in its own process (`mac-close-out.sh` runs it when the test process dies) | Mac, Linux |
| [check-release-harness.sh](check-release-harness.sh) | Builds the three shipping variants (Release, Internal, Beta) and checks each bundle: no DEBUG or UI-test harness (`DVUITest`, `UITestComposition`, `ScriptedPurchaseStore`, the DEBUG launch arguments, …), and a privacy manifest that declares every required-reason API the executable references. Run it before archiving; `mac-close-out.sh --with-app` runs it (`--no-build`) on its own builds, and `testflight-upload.sh` on the archived app (`--app <Longroad.app> <configuration>`) | Mac |
| [name-screenshots.py](name-screenshots.py) | Renames the screenshots `xcresulttool` exports to `<screen>_<language>_<appearance>_<text size>.png` (called by `mac-close-out.sh`) | Mac |
| [check.sh](check.sh) | Every check off the Mac in one command, before a push (6 December 2026): the repository's hygiene, the string catalog, the generated files, the Python tools' tests on the pinned imaging versions and on Python 3.9, side by side in about 4 minutes; `--full` adds the Swift package's tests and the app's type-check (about 45). Makes its pinned environments in `${TMPDIR:-/tmp}`; a table at the end, and what the unpushed commits add to the history | Linux |
| [repo-check/](repo-check/) | `repo_check.py` (6 December 2026): conflict markers, relative links in the docs, secrets (named, never printed), files over 5 MiB not in `large-files.txt`, standard-library Python that 3.9 cannot run, a tool this index does not name; about 10 seconds, on every push to the work branch and `main` (`.github/workflows/repo-check.yml`) and in `check.sh`; tests in `tests/` | Any |
| [screenshot-diff/](screenshot-diff/) | `screenshot_diff.py keep docs/ui-screenshots` (6 December 2026): a new screenshot that shows the same as the committed one (same size; no channel more than 3 levels apart; at most 1% of the pixels different) gets the committed bytes back, so git stores nothing new for it; prints the ones that changed. Standard library only (its own PNG reader); `compare <old> <new>` for a look by hand; tests in `tests/` | Any |
| [pull-device-store.sh](pull-device-store.sh) | Copies the store and the App Group settings from a physical iPhone to this Mac, for `lr-inspect` ([below](#real-data-check-lr-inspect)) | Mac + a physical iPhone |
| [strings.py](strings.py) | The string catalog tool: `add` / `remove` / `format` / `check` / `merge` (the git merge driver) / `selftest` (its own tests; `linux-check/python-tests.sh` runs them since 14 December 2026) | Any |
| [linux-check/](linux-check/) | The Linux self-check in the cloud: `setup-swift.sh` installs Swift 6.2; `run.sh [--filter …]` first runs `notebook-icons/build.py --check`, then the Python tools' tests (`python-tests.sh`; `LINUX_CHECK_PYTHON_TESTS=0` skips them), then builds and runs the tests of the pure-logic packages, HealthKitSource and the replay lab; since 12 November 2026 it also fails on slow type-checks (`typecheck-time.py`, [below](#linux-self-check-in-the-cloud)) | Linux |
| [notebook-icons/](notebook-icons/) | The generator of the Field Notebook's icons, rating figures and frame marks (one pen-pressure model) → `Shared/Notebook.xcassets`; `--check` compares byte for byte, `--verify-mocks` compares with the mock-ups character for character, `--preview` draws a comparison sheet | Any (Linux's output is the authority) |
| [whoop_probe.py](whoop_probe.py) | Measures WHOOP API v2's runtime behaviour (PKCE, the distribution of scoring delays; items 0–3 of the on-device checklist) | Any, with WHOOP developer credentials |
| [experiment_analysis_reference.py](experiment_analysis_reference.py) | An independent reference implementation of the experiment analysis, the source of the expected values of golden tests such as `AnalysisGoldenTests` (numpy) | Any |
| [regression_only_joseph.py](regression_only_joseph.py) | An independent cross-check of `.regressionOnly`'s full-matrix Joseph update (R4-5-2), the source of `RegressionOnlyJosephTests`' expected values | Any |
| [forecast_scoring_reference.py](forecast_scoring_reference.py) | Independent reference values for the EV-3 scoring harness (`Sources/ForecastScoring`): Student-t and normal CRPS by numerical integration of the definition, elementary log scores, PIT values and the t₂ quantile, a CORP example with a brute-force isotonic fit, and Weigel's ensemble expectation in exact rationals; `Tests/ForecastScoringTests` pins what it prints (numpy) | Any |
| [rd1_band_uncertainty_reference.py](rd1_band_uncertainty_reference.py) | Independent reference values for RD-1's band uncertainty (`ModelEngine.SWCBandUncertainty`): the AR(1) statistics with numpy matrices (v, Satterthwaite's ν and σ̂, the adjacent-pair φ), P(U ≤ τ) by Gauss–Legendre over the χ² density itself, and the daily and hysteresis positions; `Tests/ModelEngineTests/SWCBandUncertaintyTests.swift` pins what it prints (numpy) | Any |
| [replay-fold.py](replay-fold.py) | Folds replay sections from a GitHub Actions log back into `docs/replay-results.md`. A manual follow-up: `macos-verify.yml` does not call it; a person who copies the replay sections out of that workflow's job log runs it on them. On the Mac the CLI writes the document directly | Any |
| [replay-realism/](replay-realism/) | Research TS-6: the replay lab's synthetic users against open wearable data. `fetch.py` takes the smallest useful subset of LifeSnaps, sleep-accel and BIDSleep (HTTP range requests, outside the repository), `dump-synthetic.sh` writes the null population's nights from a scratch package, `realism.py` computes the same realism statistics on both (standard library; run with `python3 -I`). A check only: it changes no generator, engine or replay number | Linux or macOS (the dump needs a Swift toolchain) |
| [linux-check/app-typecheck/](linux-check/app-typecheck/) | Type-checks App, Widget, UITests and the Mac-only packages on Linux against stub Apple frameworks (`run-all.sh`, about 15 minutes); a pre-flight for the Mac round, not a substitute | Linux |
| [motion-lab/](motion-lab/) | A record: the figure's motion grey-box of the UI animation plan (`docs/plans/2026-10-08-ui-animation-plan.md`; open `index.html` in a browser), and `check.mjs`, which measured slipping, leg straightening, ground clearance and acceleration with Playwright. Unchanged since 8 October 2026 and run by no routine: the parts lab (`examples/character-parts-lab`) and FigureRig superseded it, and [docs/artifacts/README.md](../docs/artifacts/README.md) lists the folder as the saved copy of a page of Roger's closed first claude.ai account | Any (a browser; `check.mjs`: Node with Playwright) |
| [run-simulator.sh](run-simulator.sh) | Builds the app (Debug) and opens it in the iOS Simulator with sample data (the UI tests' `-DVUITest <scenario>`, optional `light`/`dark`), to look at the picture without Xcode's UI | macOS |
| [store-screenshots.sh](store-screenshots.sh) | The App Store screenshots in one command ([below](#app-store-screenshots)): one simulator per display size, a 9:41 status bar, only `StoreScreenshotTests`, checked shots and contact sheets → `docs/store-screenshots/` | macOS |
| [store-screenshots.py](store-screenshots.py) | Its helper (standard library, Python 3.9): picks or creates the simulators, checks the shots (PNG, exact size, no alpha; none missing, alike or blank), removes an all-opaque alpha channel, draws the contact sheets; `selftest` runs its checks on synthetic data (`linux-check/python-tests.sh` runs it since 14 December 2026) | Any |
| [watercolor-art/build_scene_art.py](watercolor-art/build_scene_art.py) | The watercolor picture's art (D-UI-13): the procedural sky, hill, sun, cloud and rain, day (light) and night (dark), and the night's moon (D-UI-17) → `Sources/SceneRendering/Resources/watercolor-*.png`; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`). Until 28 October 2026 it also cut the PSD into the figure's five pieces | Any |
| [watercolor-art/build_figure_parts.py](watercolor-art/build_figure_parts.py) | The figure's 20 part images (the illustrator's PSD as cut by the parts lab, `examples/character-parts-lab/art`; or `--parts DIR`, `--ref REV`) at 0.375 image px per PSD px → `Sources/SceneRendering/Resources/figure-part-*.png`, the generated table `Sources/SceneRendering/FigurePartArt.swift` and `figure-parts.json` for the Python tools; `--check` compares pixels and both tables; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/figure_parts.py](watercolor-art/figure_parts.py) | Module: the part images composed as the app draws the PSD's drawn pose, any pose drawn strip by strip as `WatercolorFigure` draws it (`draw_pose`), and the former five pieces for the mock-ups' compositors (`docs/specs/ui-mocks/*/src/picture.py`) | Any |
| [watercolor-art/check_figure_seams.py](watercolor-art/check_figure_seams.py) | The walk's joined parts, from poses exported by `figure-rig/app-probe`, drawn as `WatercolorFigure` draws them and each strip on its own: fails on a hole through the paint (the shoe's fold at push-off) or on outlines laid down twice at the seams; `figure-rig/app-probe/run.sh check` runs it (needs `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_figure_walk.py](watercolor-art/render_figure_walk.py) | The app's walk on Home's picture as a 30-fps GIF, from poses exported by `figure-rig/app-probe` → `docs/specs/ui-mocks/walk/app-walk-C.gif`, for review off the Mac (needs `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_figure_still.py](watercolor-art/render_figure_still.py) | A still of the figure on Home's picture (wash edge, rim and recess on the pad), light and dark → `docs/specs/ui-mocks/walk/render-rest.png`, for review off the Mac (needs `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_sky_times.py](watercolor-art/render_sky_times.py) | Home's picture at several local times of day in the light and the dark appearance (D-UI-17: the picture's light follows the time of day; the day and night art, the twilight glow, the sun and the moon, the frame on each pad) → `docs/specs/ui-mocks/sky/sky-times.png` (`--weather`, `--times`), for review off the Mac; copies `SceneDaylight`'s hours and `WatercolorArt.Daylight`'s colours (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_wash_masks.py](watercolor-art/build_wash_masks.py) | Home's picture painted on the page (D-UI-14, P1): the ragged wash edge and its pooled rim as two alpha masks, @2x and @3x of the 386 × 428 pt frame → `App/Assets.xcassets/wash-edge.imageset`, `wash-rim.imageset`; a port of the mock-ups' `edges.py` (seed 3), deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_wash_recess.py](watercolor-art/build_wash_recess.py) | Home's picture sunk into the pad along its wash edge (D-UI-15 v3): two alpha masks, light and dark, @2x and @3x of the frame → `App/Assets.xcassets/wash-recess-shadow.imageset` (the walls' shadow inside the top and left; in dark also an all-round soft inner edge, D-UI-17) and `wash-recess-lip.imageset` (the lit lower-right lip), tinted in the app by `recess-shadow` and `recess-lip`; a port of the yellow-pad mock's `src/depth.py` (its light @2x matches the mock's pixel for pixel), `--params` retunes it; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_paper_art.py](watercolor-art/build_paper_art.py) | The aged pad's static art (D-UI-15 v3), light and dark, @2x and @3x → `App/Assets.xcassets/piece-ambient.imageset` (the cards' ambient shadow, a 9-slice alpha mask; its geometry is `NotebookPieceStyle`'s) and `paper-grain.imageset` (the pad's 240-pt grain tile); ports of the mock's `src/depth.py` and `src/paper.py` (their @2x match the mock's pixel for pixel); deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [figure-rig/](figure-rig/) | The walking figure's rig (`Sources/FigureRig`, D-UI-13): `intake.py DELIVERY [--figure ID]` takes the illustrator's layered art (a PSD or layer PNGs, cut by the parts lab's `tools/extract_psd.py`; it replaced `rig-assets/import_psd.py`, removed on 12 November 2026), clips and postures into the app in one command, `intake.py --check` checks that everything regenerates as committed; `gen_art.py [--lab <dir>] [--check]` writes `FigureRigArt.swift` from the parts lab's art (boxes, landmarks, painted cells; standard library only, `python3 -I`); `export_lab_poses.js` exports the lab's golden poses for `FigureRigTests` (Playwright with Chromium), `export_lab_run.js` the run's (Node); `film.py` draws a filmstrip, and `transition_jumps.py` reports the frame-to-frame jumps at each posture change, of an `app-probe/run.sh export-home` file (both for review by hand); `app-probe/run.sh check \| measure \| export` builds the app's pure figure code (`RigPoseSource` and its neighbours in SceneRendering) in a scratch package outside the repository and checks the adapter, measures strips and pose time, or exports the app's poses; `ci-tests.sh [--small-stack]` runs FigureRig's and SceneEngine's tests in a lean scratch package (`--small-stack`: with the 512 KB thread stacks of Apple platforms, as CI runs them: `.github/workflows/figure-linux.yml`); `measure-device.sh` measures the figure on an iPhone connected to the Mac (Instruments traces from an optimized build, summarised by `measure_summary.py`); the README describes the rig | Any (`app-probe`, `ci-tests.sh`: a Swift toolchain; `measure-device.sh`: macOS with Xcode and an iPhone) |
| [widget-bake/](widget-bake/) | The drawn widget's bake (D-UI-21): `bake.sh --drawn …` runs `drawn_bake.py`, which bakes the drawn loops, sequences, age packs and cycles into the 487 timer fonts and their table `drawn-loops.json` that ship in `Widget/DrawnFigure/` for the Internal and Beta builds, with their checks, twice (every font byte-identical), then the bake's tests; `--install` puts them in place. The full current command is in `bake.sh`'s header and in [docs/handoffs/widget-animation.md](../docs/handoffs/widget-animation.md) (with `--ages` and `--cycles`). Its inputs, `drawn-frames/`, `drawn-sequences/` (with the `*-played` folders), `drawn-ages/` and `drawn-cycles/`, are also the sources of `drawn-home/pack.py`, which feeds `App/DrawnHome`; `generation/` records how the drawn frames were made. Its tests (`tests/test_widget_bake.py`) run in `linux-check/python-tests.sh`, `check.sh` and `.github/workflows/tools-linux.yml`. The rig path (`bake.sh` without `--drawn`) is the earlier research, step 2 of the widget animation plan (`docs/plans/2026-11-02-widget-animation-plan.md`, `docs/research/2026-11-04-widget-bake.md`): the production figure's poses from the app's own code via `probe/probe.sh`, drawn with the illustrator's parts, into timer-font banks (plan A: transparent figure tiles; plan B: the MVP's opaque stack), with `--install` into `examples/widget-animation-mvp/Banks`; `Adapter/linux-probe.sh` tests the adapter from `SceneParameters` to a bank against the real SceneEngine. The drawn frames superseded it (D-UI-21), but `drawn_bake.py` still imports helpers from its `widget_bake.py`, so it is not removable as it stands | Any (Python 3 for a scratch virtual environment with the pinned Pillow, numpy and fontTools; the rig path also needs a Swift toolchain) |
| [drawn-home/](drawn-home/) | `pack.py` (1 December 2026, D-UI-23): packs the drawn figure's frames for the scene Home (`App/DrawnHome/`) from the sources the widget's bake reads (the eight age packs and the child's six loops, played at 15 fps; the child's two sequences, at 10 fps); `pack.py check` checks the packed frames against those sources ([handoffs/drawn-home.md](../docs/handoffs/drawn-home.md)) | Linux or Mac, in the bake's pinned environment (`tools/check.sh` runs the check) |
| [drawn-moves/](drawn-moves/) | `moves.json`, the one table of the drawn figure's idle moves (2 December 2026), and `moves.py`, its reader and checks; the app's scheduler and the widget's idle cycles are composed from it ([README](drawn-moves/README.md)) | Linux or Mac |
| [figure-frames/ingest/](figure-frames/ingest/) | `matte.py` (with `fflib.py`): a figure on a plain background becomes the figure with a soft alpha; the widget bake's generation kit mattes its clips with it (`widget-bake/generation/lib/extract.py`) | Linux or Mac (Pillow, NumPy) |
| [widget-sim-check.sh](widget-sim-check.sh) | The drawn widgets' simulator check (18 November 2026): a simulator of its own with the status bar pinned, the Internal build, one UI test that places both drawn widgets, then the screenshots' analysis (`widget-sim-check/`: in phase, first frames, memory) | Mac |
| [mac-build-lock.sh](mac-build-lock.sh) | One Longroad build at a time on the Mac (27 November 2026): the scripts that build take this lock before anything else | Mac, called by the round, the upload and the widget check |
| [mac-build-volume.sh](mac-build-volume.sh) | The build cache volume on Roger's T7 ("Longroad Build"), mounted and readable before a script uses it (28 November 2026) | Mac, called by the same scripts |
| [mac-stay-awake.sh](mac-stay-awake.sh) | Keeps the Mac fully awake while a build runs (30 November 2026): `caffeinate -i` alone does not hold a dark wake | Mac, called by the same scripts |
| [mac-disk-room.sh](mac-disk-room.sh) | Room on the Mac's own disk before a script builds (25 November 2026): with too little, clears the caches a round may clear, else stops with what to free | Mac, called by the same scripts |
| [mac-progress.sh](mac-progress.sh) | A line every five minutes while the round's UI tests write only to their log (15 December 2026): the minutes so far and how many tests have ended, so a quiet terminal does not look stuck | Mac, started and stopped by `mac-close-out.sh` |
| [xcode-cloud.py](xcode-cloud.py) | Reads and starts Xcode Cloud builds through the App Store Connect API ([docs/xcode-cloud.md](../docs/xcode-cloud.md)); the key comes from the environment, never from the repository | Anywhere the key is set (standard library, Python 3.9) |

The other scripts in [watercolor-art/](watercolor-art/) (each says more in its docstring; run with `python3 -I`):

- Checks that run in a routine: `check_scene_picture.py` checks that `scene_picture.py` (a module: the picture's composition
  copied from SceneRendering for the Python tools) is the Swift's, value for value, from the probe's `export-layout`;
  `figure-rig/app-probe/run.sh check` runs it (in `.github/workflows/figure-linux.yml`).
- Manual checks and measures: `check_scene_ink.py`, the contrast of the scene Home's words over the picture in each weather
  and light; `measure_joint_lines.py`, how dark the lines across the moving figure's joints are, per joint, from the app's
  poses; `fill_coat_shadow.py`, which lifts the near arm's painted shadow out of the child's coat (interim art; a report by
  default, the repaired part with `OUT.png`).
- Manual review renders, from the app's own poses (`figure-rig/app-probe/run.sh export…`): `render_figure_action.py`, actions
  on Home's picture as GIFs; `render_figure_alive.py`, Home's figure through its postures as Release plays them, a captioned
  GIF; `render_figure_home.py`, Home's picture with the figure as an MP4, panels side by side, captioned in Chinese for Roger;
  `render_figure_pair.py`, two runs side by side as one GIF for before and after; `render_picture.py`, Home's picture as
  picture 2 draws it (stills over the slope tiers, the skies, the contact shadow); `render_scene_screen.py`, the scene Home's
  full-screen picture with the figure (no words).

## Mac validation

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

| Option | Effect |
|---|---|
| `--slow` | The full suite (`DV_SLOW_TESTS=1`); needed once before a merge into `main` |
| `--with-app` | Also builds the app and the widget (needs xcodegen); the warning counts go into the commit message |
| `--ui-tests` | Also runs `LongroadUITests` on a simulator (implies `--with-app`); the screenshots are scaled down and brought back to `docs/ui-screenshots/`. Then `NotebookFitTests` again on an iPhone 17 Pro Max at its own width, with its pictures (`fit_*`, 30 November 2026). Each simulator's status bar is pinned at 9:41 for its pass, and a new picture that shows the same as the committed one within rendering noise gets the committed bytes back (`tools/screenshot-diff/`, 6 December 2026): a round adds to the history only the pictures that changed, and the commit message lists them |
| `--full-audit` | Roger's full check ("全员检查", implies `--ui-tests`): also the 18 accessibility audits added on 8 November 2026 (about 10 more minutes; exports `TEST_RUNNER_DV_FULL_AUDIT=1`), and `NotebookFitTests` in Chinese on every Notebook page (30 November 2026). Without it they are skipped with their reason. Only when Roger asks for it |
| `--skip-tests` / `--skip-replay` | Skips the tests / skips the final replay (`--final` in four parts, section 37, about 30–40 minutes) |
| `--compile-only` | Compile and stop (about 10 minutes): the package with its tests, the app and widget for the iOS Simulator in Debug and Release, the release harness check on Release; a "Mac compile check" result commit, exit status 1 when something did not compile. For a quick check before a full round or before merging a lane |
| `LONGROAD_LOG_ROOT=<dir>` | Where the rounds' log folders go (default `/Volumes/Longroad Build/close-out-logs/` when Roger's T7 build-cache volume is mounted or can be mounted, else `~/longroad-close-out-logs/`; one `<date>-<time>-<commit>/` per round, the newest 5 kept; `/tmp/longroad-close-out` links to the newest) |
| `LONGROAD_BRANCH=<branch>` | The branch to validate (default: the checked-out branch; `main` is refused). After its pull the script runs the branch's own copy |
| `LONGROAD_UI_ONLY=<tests>` | Space-separated UI test classes or `Class/testMethod`s to run instead of the whole `LongroadUITests` suite (a re-check of the tests a small fix can reach, after a full round); the screenshots it brings back are added to `docs/ui-screenshots/` instead of replacing the last full round's set, and the summary names the subset |
| `LONGROAD_MIN_FREE_MB=<MB>` | The room the round needs on the Mac's own disk (default 6144); with less, `tools/mac-disk-room.sh` clears the regenerable caches and, if that is not enough, the round stops before it builds anything |
| `LONGROAD_BUILD_LOCK=<file>` | The lock that keeps one Longroad build at a time on the Mac (`tools/mac-build-lock.sh`, default `/tmp/longroad-mac-build.lock`; 27 November 2026). The round takes it before it pulls, and stops at once, naming the other, while another round, widget check or archive is running |
| `LONGROAD_DERIVED_DATA=<dir>` | The round's own DerivedData folder for every xcodebuild build and test (default `/Volumes/Longroad Build/DerivedData-LongroadCloseOut` when that volume is mounted or can be mounted, else `~/Library/Developer/Xcode/DerivedData-LongroadCloseOut`). Kept between rounds, so builds stay incremental, and safe to delete at any time. Not Xcode's default folder: with Xcode.app open on the project, its own builds and indexing share that folder's build database |
| `LONGROAD_BUILD_VOLUME=<dir>` | The T7's build cache volume (default `/Volumes/Longroad Build`; its image is `LONGROAD_BUILD_IMAGE`, `tools/mac-build-volume.sh`). Right after the build lock, before the pull, the round has it mounted and readable: it mounts the image when the T7 is connected and repairs a dead mount. When the volume cannot be had, a round whose `LONGROAD_DERIVED_DATA`, `LONGROAD_LOG_ROOT` or `LONGROAD_SWIFT_SCRATCH` points into it stops there, having pulled and built nothing; otherwise it builds on the Mac's own disk |

Every round compiles first: `swift build --build-tests` (what `swift test` builds, so the test run does not build again) and the
app scheme for the iOS Simulator in Debug (`swift test` compiles for macOS and cannot see an API the iOS SDK rejects). A failure
stops the round there, and the result commit carries the compile errors. A link failure in that step keeps the linker's own words,
then `swift package clean` and one more build (an incremental build can leave products that reference an old symbol); both
results go into the commit message. When `swift test` crashes or never prints its summary, `swift-test-triage.sh` names the tests
in flight, copies the newest test-process crash report from `~/Library/Logs/DiagnosticReports` into the log folder (its crashed
thread's first 30 frames go into the commit), and re-runs every test target in its own process (`--skip-build --filter
'^<Target>\.'`), so one crash no longer hides the other targets' results. The UI tests are skipped when the Debug app build
failed. The result commit and its summary lines are in English; the known CoreData checksum noise is left out of the failing
lines.

## App Store screenshots

Run it once the illustrator's final art is in the app ([release doc, section 4](../docs/release/app-store-submission.md)):
store screenshots of placeholder art read as an unfinished app. About 15–25 minutes.

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/store-screenshots.sh
```

| Option | Effect |
|---|---|
| `--locales en-US,zh-Hans` | Also Simplified Chinese (default: `en-US` only) |
| `--devices iPhone-17-Pro` | One display size (default: both, `iPhone-17-Pro-Max,iPhone-17-Pro`) |
| `--push` | Then commit `docs/store-screenshots/` and push the checked-out work branch (refuses `main`) |
| `LONGROAD_STORE_TMP=<dir>` | Where logs, result bundles and build products go (default `/tmp`) |

- **Devices.** One simulator per App Store display size, created on the first run on the newest iOS runtime and reused:
  "Longroad Store iPhone 17 Pro Max" (1320 × 2868, Dynamic Island large display, 6.9-inch) and "Longroad Store iPhone 17
  Pro" (1206 × 2622, Dynamic Island medium display, 6.3-inch: the size App Store Connect requires). Each boots in the light
  appearance with the status bar set to 9:41, full Wi-Fi and cellular bars and a full battery
  (`xcrun simctl status_bar … override`).
- **Stops.** The app and its UI tests are built once (Debug); then only `StoreScreenshotTests` runs, once per simulator. Its
  stops are in `UITests/Support/StoreScreenshots.swift`, one line each, numbered in product-page order; every stop runs as
  the public build (`-DVPublicBuild`), light, at the default text size, with the UI tests' synthetic data, and fails if its
  screen shows WHOOP, trial wording or a price. The test is skipped in every other run, so the close-out round does not take
  the set.
- **Checks.** `store-screenshots.py collect` reads the manifest the test attaches and fails on a missing stop, a size other
  than the display's exact pixels, anything but a PNG, transparency (an all-opaque alpha channel is removed, since App Store
  Connect refuses alpha channels), two identical shots or more than 10 per size; the contact sheet fails on a blank shot.
  Any failure leaves `docs/store-screenshots/` as it was and keeps the logs and the shots that passed in
  `/tmp/longroad-store-screenshots/`.
- **Output.** `docs/store-screenshots/<locale>/<device>/NN-<stop>.png` (upload each folder's files in order to the matching
  display size), `docs/store-screenshots/<locale>/contact-sheet-<device>.png` and `docs/store-screenshots/last-run.txt`
  (commit, Xcode, runtime, stops).
- The times inside the app (the weather, the focus session's start) follow the Mac's clock; the script warns when it runs
  outside 08:00–19:00.
- Off the Mac: `python3 -I tools/store-screenshots.py selftest` checks the PNG handling, the alpha removal and the simulator
  choice.

## Linux self-check in the cloud

```sh
tools/linux-check/setup-swift.sh                      # once: the toolchain layer of the official swift:6.2 image from mirror.gcr.io (checked against its digest)
tools/linux-check/run.sh                              # everything; or --filter InsightsTests
LINUX_CHECK_DIR=<dir> tools/linux-check/run.sh        # another place for the worktree (default /tmp/longroad-linux-check)
python3 -I tools/linux-check/typecheck-time.py package  # after a run: the slow type-check guard alone (run.sh runs it)
python3 -I tools/linux-check/typecheck-time.py package --expression-ms 300 --function-ms 1000  # the slowest, for measuring
```

`run.sh` first checks the Field Notebook marks' generated files (`notebook-icons/build.py --check`; it stops on any difference),
then syncs the current working tree into a separate worktree and puts `Package.swift.linux` in place (Ingestion takes only the
files that import pure packages; HealthKitSource gets `os-shim/`'s stand-in for `os.Logger`; since 9 November 2026 Storage's
index step and its SQLite tests with the system SQLite, which `sqlite3-shim/` names `SQLite3` as the SDKs do, when
libsqlite3-dev's header is installed), builds, runs the tests, and at the end prints the names of the failing tests. Every
failure counts: since TS-4
(1 November 2026) the bitwise fingerprint tests carry a glibc value beside the macOS one (the macOS value stays the authority),
so the run is expected to be fully green (`docs/architecture.md`, sections 6 and 7).

Slow type-checks (12 November 2026): after the build, `run.sh` runs `typecheck-time.py package`, which type-checks every module
of the Linux package again (SwiftPM's own commands, with `-typecheck` and the frontend's timing warnings) and fails the run on any
expression over 2 s or function body over 6 s of type-checking, printed as `path:line:column  <ms>  <what>`, slowest first. The
Mac's type checker rejects what Linux's accepts slowly (the round on `78226561` stopped on an expression Linux took 10.7 s over):
break a reported expression into explicitly typed steps. It adds about 1.5 minutes; `LINUX_CHECK_TYPECHECK_TIME=0` skips it for
a quick filtered run, never before a Mac round. `app-typecheck/run-all.sh` applies the same limits to the App, Widget, UITests and
the Mac-only code. Limits and measurements: `docs/architecture.md`, section 7.

## Real-data check (`lr-inspect`)

Copies the app's store from the phone to this Mac, runs the engine over the real history once, and writes a Markdown check
report. **The data is processed only on this Mac**: the copy lands in a local temporary folder, `lr-inspect` makes a second
temporary copy before it opens anything (the original copy stays unchanged to the byte), and the report goes to standard output.

```sh
# 1. Connect the phone to this Mac and unlock it; first swipe Longroad away in the app switcher (only then are the copied -wal and the main file a snapshot of the same moment).
tools/pull-device-store.sh                 # picks the first available iPhone; -d <device> names the device, -o <dir> the destination (a new or empty folder)
# 2. The report (a release build: the production calibration budget of 10⁴ AR(1) paths; a debug build is more than ten times slower)
swift run -c release lr-inspect <the folder step 1 printed> > report.md
# 3. Delete them when done (they hold health data)
rm -rf <that folder> report.md
```

- It copies `VitalsStore/` under the App Group `group.com.longroad.app` (`default.store` and `-wal` / `-shm` /
  `schema-version`), together with `Library/Preferences/group.com.longroad.app.plist` (the holiday region, the device-change
  date, the VO2 max calibration). Without the `-wal` the store can still be read, but the writes after the last checkpoint are
  lost; the report's header says so. When no region is chosen in Settings the phone follows the iPhone's region, which the Mac
  cannot read: by default this Mac's region is used; when they differ, add `--region <XX>`.
- The profile (sex, age) and the seed come by default from the engine snapshot in the store; when the engine has not run on the
  phone yet, give them with `--sex male|female --age <years>`. `lr-inspect --help` lists every option (`--simulations` lowers the
  calibration budget for a quick trial run only, and the report marks the values "非生产值" (not production values);
  `--no-sweep` skips the slowest one, the forecast-constant sweep).
- The report's sections: data coverage; item 0, the direction of the WHOOP cycle model; the engine's full replay (the daily
  slope tier, acute calls, CUSUM, SWC, degradation); feature distributions against the cold-start priors; the baseline age; the
  spirit forecast and its sensitivity; the degradation histogram; section 8, SRI and missed wear; section 9, acute scale
  diagnostics; section 10, cycle phase and gating; section 11, cross-source offsets; section 12, the data products'
  distributions (haze, confidence, display tier, readiness explanations, "有点不对劲" (something is a bit off), personal
  experiments, the feel check-ins' agreement rate); section 13, Apple's night sources. Only proportions, counts and sample sizes
  are listed. Section 14, Apple night quality in shadow (DQ-1): per rule, the nights it would change and by how much (differences and
  multipliers, no values), and the tier changes from a second full replay with the shadow's values (one per rule set that
  changes a row, at most four). Section 16, unlabelled level shifts in shadow (RD-2): per series (sleeping RHR; ln RMSSD or
  ln SDNN) the nights used and skipped, the restarts and the changepoint alarms (date, direction, change start, size in SDs),
  each with the tier and the long-term layer's reports in the 56 nights after it (no values). Read it alone with
  `sed -n '/^## 16\. /,/^## 17\. /p' report.md`. Section 17, the figure's daily age in shadow (rule A, adopted on 10 November
  2026; `docs/field-validation.md` item 82): the shipped rule (`Insights.DailyFigureAge`) over section 3's replay, the last 90
  days as a strip of levels (one character a day), the count of each level, the change rate, the run lengths, how and why each
  level was decided, and per day the score's parts (heart, sleep length, bedtime, steps) in SDs of the person's own normal, beside
  the levels the phone recorded at its own settlements (no values). Read it alone with `sed -n '/^## 17\. /,$p' report.md`.
- The report's logic is in `Sources/InspectCore` (with tests); `Sources/lr-inspect` only parses the arguments and prints. Neither goes into the app or the widget.
