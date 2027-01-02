# tools

| 脚本 | 用途 | 在哪跑 |
|---|---|---|
| [generate-project.sh](generate-project.sh) | Generates `Longroad.xcodeproj` from `project.yml` (xcodegen), with `VERSION`, `DEVELOPMENT_TEAM` and the build number: `LONGROAD_BUILD_NUMBER`, else Xcode Cloud's `CI_BUILD_NUMBER`, else the commit count in a full clone (a shallow clone is refused); a number at or below the last upload ([docs/release/builds.md](../docs/release/builds.md)) is a warning, and an error with `LONGROAD_REQUIRE_UPLOADABLE=1` | Mac |
| [testflight-upload.sh](testflight-upload.sh) | Archives a shipping scheme (default `Longroad Beta`) into `~/Library/Developer/Xcode/Archives/` (the Organizer lists it), runs the release harness check on the archived app, and uploads it to TestFlight with an App Store Connect API key on the Mac (`~/.appstoreconnect/private_keys/AuthKey_<KEY ID>.p8`, IDs from the environment or `~/.config/longroad/asc.env`) and [release/ExportOptions-testflight.plist](release/ExportOptions-testflight.plist); without a key it stops after the archive with the Organizer's steps. Prints the row for `docs/release/builds.md`, and leaves its outcome on the work branch by itself (`mac-report.sh`, [below](#what-a-mac-step-leaves-on-the-branch-by-itself)) | Mac |
| [mac-close-out.sh](mac-close-out.sh) | The Mac round in one go: compile first (the package with its tests, the app for the iOS Simulator; a failure stops the round), tests, the shipping builds and the release harness check, UI tests and screenshots, the optional final replay; the results go back to the work branch as one commit, the logs to `~/longroad-close-out-logs/` ([below](#mac-上的验证)); a round that stops before that commit is pushed leaves a report instead (`mac-report.sh`) | Mac |
| [swift-test-triage.sh](swift-test-triage.sh) | Crash triage for `swift test`: the tests that started and never finished, the signal, the newest test-process crash report, and every test target re-run in its own process (`mac-close-out.sh` runs it when the test process dies) | Mac, Linux |
| [check-release-harness.sh](check-release-harness.sh) | Builds the three shipping variants (Release, Internal, Beta) and checks each bundle: no DEBUG or UI-test harness (`DVUITest`, `UITestComposition`, `ScriptedPurchaseStore`, the DEBUG launch arguments, …), a privacy manifest that declares every required-reason API the executable references, and in every one the pictures and registered fonts the scene Home and the moving widget draw from (the same in Release as in Beta, D-UI-34). Run it before archiving; `mac-close-out.sh --with-app` runs it (`--no-build`) on its own builds, and `testflight-upload.sh` on the archived app (`--app <Longroad.app> <configuration>`). Its tests, on a stand-in bundle: `tools/release-harness/tests` | Mac; its tests Linux too |
| [name-screenshots.py](name-screenshots.py) | 把 `xcresulttool` 导出的截图按 `<屏>_<语言>_<深浅>_<字号>.png` 改名（`mac-close-out.sh` 调用） | Mac |
| [check.sh](check.sh) | Every check off the Mac in one command, before a push (6 December 2026): the repository's hygiene, the string catalog, the generated files, the Python tools' tests on the pinned imaging versions and on Python 3.9, side by side in about 4 minutes; `--full` adds the Swift package's tests and the app's type-check (about 45). Makes its pinned environments in `${TMPDIR:-/tmp}`; a table at the end, and what the unpushed commits add to the history | Linux |
| [repo-check/](repo-check/) | `repo_check.py` (6 December 2026): conflict markers, relative links in the docs, secrets (named, never printed), files over 5 MiB not in `large-files.txt`, standard-library Python that 3.9 cannot run, a tool this index does not name; about 10 seconds, on every push to the work branch and `main` (`.github/workflows/repo-check.yml`) and in `check.sh`; tests in `tests/` | Any |
| [ui-again/](ui-again/) | `ui_again.py` (30 December 2026, called by `mac-close-out.sh` after each pass of the UI tests): the tests that are red for nothing but the simulator not having started the app within XCTest's minute, and what their second run, alone, settled. Never a test that has found anything else, never a third run, none when they are more than 12. Standard library only; tests in `tests/` | Any |
| [screenshot-diff/](screenshot-diff/) | `screenshot_diff.py keep docs/ui-screenshots` (6 December 2026): a new screenshot that shows the same as the committed one (same size; no channel more than 3 levels apart; at most 1% of the pixels different) gets the committed bytes back, so git stores nothing new for it; prints the ones that changed. Standard library only (its own PNG reader); `compare <old> <new>` for a look by hand; tests in `tests/` | Any |
| [pull-device-store.sh](pull-device-store.sh) | 把真机上的库与 App Group 设置拷到本机，给 `lr-inspect` 用 | Mac + 真机 |
| [strings.py](strings.py) | 字串目录工具：`add` / `remove` / `format` / `check` / `merge`（git 合并驱动）/ `selftest` | 任意 |
| [linux-check/](linux-check/) | 云端 Linux 自查：`setup-swift.sh` 装 Swift 6.2，`run.sh [--filter …]` 先跑 `notebook-icons/build.py --check`，再编并跑纯逻辑包、HealthKitSource 与回放实验室的测试; since 12 November 2026 it also fails on slow type-checks (`typecheck-time.py`, [below](#云端-linux-自查)) | Linux |
| [notebook-icons/](notebook-icons/) | Field Notebook 图标、评分小人与外框记号的生成器（一个笔压模型）→ `Shared/Notebook.xcassets`；`--check` 逐字节比较、`--verify-mocks` 与样稿逐字比较、`--preview` 出对照表 | 任意（以 Linux 输出为准） |
| [whoop_probe.py](whoop_probe.py) | WHOOP API v2 的运行时行为实测（PKCE、打分延迟分布；实机清单第 0–3 项） | 任意，要 WHOOP 开发者凭据 |
| [experiment_analysis_reference.py](experiment_analysis_reference.py) | 实验分析的独立参考实现，`AnalysisGoldenTests` 等金标准测试的期望值来源（numpy） | 任意 |
| [regression_only_joseph.py](regression_only_joseph.py) | `.regressionOnly` 全矩阵 Joseph 更新的独立对拍（R4-5-2），`RegressionOnlyJosephTests` 的期望值来源 | 任意 |
| [forecast_scoring_reference.py](forecast_scoring_reference.py) | Independent reference values for the EV-3 scoring harness (`Sources/ForecastScoring`): Student-t and normal CRPS by numerical integration of the definition, elementary log scores, PIT values and the t₂ quantile, a CORP example with a brute-force isotonic fit, and Weigel's ensemble expectation in exact rationals; `Tests/ForecastScoringTests` pins what it prints (numpy) | Any |
| [rd1_band_uncertainty_reference.py](rd1_band_uncertainty_reference.py) | Independent reference values for RD-1's band uncertainty (`ModelEngine.SWCBandUncertainty`): the AR(1) statistics with numpy matrices (v, Satterthwaite's ν and σ̂, the adjacent-pair φ), P(U ≤ τ) by Gauss–Legendre over the χ² density itself, and the daily and hysteresis positions; `Tests/ModelEngineTests/SWCBandUncertaintyTests.swift` pins what it prints (numpy) | Any |
| [replay-fold.py](replay-fold.py) | 把 GitHub Actions 日志里的回放节拼回 `docs/replay-results.md`（只在 `macos-verify.yml` 的回放路径上用；Mac 上 CLI 直接写文档） | 任意 |
| [age-sim/](age-sim/) | How far body age moves from real age, before and after AgeEngine 3.8.0, for made-up people (24 December 2026, `docs/plans/2026-12-24-clear-first-minute.md`, section 4): `simulate.py`, `watch_error.py`, `everyday.py` (two short tables of the same people), and `golden.py` for the engine tests' expected values. Reads nothing from the app | anywhere (Python 3 with numpy) |
| [replay-realism/](replay-realism/) | Research TS-6: the replay lab's synthetic users against open wearable data. `fetch.py` takes the smallest useful subset of LifeSnaps, sleep-accel and BIDSleep (HTTP range requests, outside the repository), `dump-synthetic.sh` writes the null population's nights from a scratch package, `realism.py` computes the same realism statistics on both (standard library; run with `python3 -I`). A check only: it changes no generator, engine or replay number | Linux or macOS (the dump needs a Swift toolchain) |
| [linux-check/app-typecheck/](linux-check/app-typecheck/) | Type-checks App, Widget, UITests and the Mac-only packages on Linux against stub Apple frameworks (`run-all.sh`, about 15 minutes); a pre-flight for the Mac round, not a substitute | Linux |
| [linux-check/app-tests/](linux-check/app-tests/) | Runs the tests of AppCore, AppPresentation, WidgetCore, SceneRendering, InspectCore, Ingestion and WhoopClient on Linux against stand-ins that work (`run.sh [<target>[.<suite>]]`, about 8 minutes from scratch); the tests that need Apple's own frameworks are listed in `known-gaps.txt`. A pre-flight too | Linux |
| [motion-lab/](motion-lab/) | 人物动作灰模（浏览器打开 `index.html`）；`check.mjs` 用 Playwright 量打滑、伸直、离地与加速度（UI 动画实施说明书） | 任意 |
| [run-simulator.sh](run-simulator.sh) | Builds the app (Debug) and opens it in the iOS Simulator with sample data (the UI tests' `-DVUITest <scenario>`, optional `light`/`dark`), to look at the picture without Xcode's UI | macOS |
| [store-screenshots.sh](store-screenshots.sh) | The App Store screenshots in one command ([below](#app-store-screenshots)): one simulator per display size, a 9:41 status bar, only `StoreScreenshotTests`, checked shots and contact sheets → `docs/store-screenshots/` | macOS |
| [store-screenshots.py](store-screenshots.py) | Its helper (standard library, Python 3.9): picks or creates the simulators, checks the shots (PNG, exact size, no alpha; none missing, alike or blank), removes an all-opaque alpha channel, draws the contact sheets; `selftest` runs its checks on synthetic data | Any |
| [watercolor-art/build_scene_art.py](watercolor-art/build_scene_art.py) | The watercolor picture's art (D-UI-13): the procedural sky and hill, day (light) and night (dark), and the figure's shadow → `Sources/SceneRendering/Resources/watercolor-*.png`; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`). Until 28 October 2026 it also cut the PSD into the figure's five pieces | Any |
| [watercolor-art/build_sky_pieces.py](watercolor-art/build_sky_pieces.py) | The pieces of the sky (D-UI-32): the sun, the moon, the fair cloud, the rain's cloud and its veil, painted as wet washes on the coast's own paper → `Sources/SceneRendering/Resources/watercolor-{sun,moon,cloud,raincloud,rain}*.png`; `--check` compares, `--sheet` writes them large on their skies; its suite (`watercolor-art/tests`) also measures what they mean: how much of the light the cloud hides, and how light each cloud stands on its sky; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_figure_parts.py](watercolor-art/build_figure_parts.py) | The figure's 20 part images (the illustrator's PSD as cut by the parts lab, `examples/character-parts-lab/art`; or `--parts DIR`, `--ref REV`) at 0.375 image px per PSD px → `Sources/SceneRendering/Resources/figure-part-*.png`, the generated table `Sources/SceneRendering/FigurePartArt.swift` and `figure-parts.json` for the Python tools; `--check` compares pixels and both tables; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/figure_parts.py](watercolor-art/figure_parts.py) | Module: the part images composed as the app draws the PSD's drawn pose, any pose drawn strip by strip as `WatercolorFigure` draws it (`draw_pose`), and the former five pieces for the mock-ups' compositors (`docs/specs/ui-mocks/*/src/picture.py`) | Any |
| [watercolor-art/check_figure_seams.py](watercolor-art/check_figure_seams.py) | The walk's joined parts, from poses exported by `figure-rig/app-probe`, drawn as `WatercolorFigure` draws them and each strip on its own: fails on a hole through the paint (the shoe's fold at push-off) or on outlines laid down twice at the seams; `figure-rig/app-probe/run.sh check` runs it (needs `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_figure_walk.py](watercolor-art/render_figure_walk.py) | The app's walk on Home's picture as a 30-fps GIF, from poses exported by `figure-rig/app-probe` → `docs/specs/ui-mocks/walk/app-walk-C.gif`, for review off the Mac (needs `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_figure_still.py](watercolor-art/render_figure_still.py) | A still of the figure on Home's picture (wash edge, rim and recess on the pad), light and dark → `docs/specs/ui-mocks/walk/render-rest.png`, for review off the Mac (needs `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_living_widget.py](watercolor-art/render_living_widget.py) | The picture of the Home Screen widget in which he lives (D-UI-31): the coast, the sky's piece, his pool of shadow and a drawn frame of him, on the four roads by day, under cloud, in rain and at night, both families on one sheet (`sheet`; `--unknown`: days without a reading); `check` (`tools/check.sh` runs it): the lighthouse whole in sight, sea in sight, sky over the grass, the dashes 3:1, on every size, slope and fortieth of the road; `layout` holds what [watercolor-art/widget_coast.py](watercolor-art/widget_coast.py) copies of the Swift against the Swift's numbers (in `figure-rig/app-probe/run.sh check`); off the Mac (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/render_sky_times.py](watercolor-art/render_sky_times.py) | Home's picture at several local times of day in the light and the dark appearance (D-UI-17: the picture's light follows the time of day; the day and night art, the twilight glow, the sun and the moon, the frame on each pad) → `docs/specs/ui-mocks/sky/sky-times.png` (`--weather`, `--times`), for review off the Mac; copies `SceneDaylight`'s hours and `WatercolorArt.Daylight`'s colours (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_wash_masks.py](watercolor-art/build_wash_masks.py) | Home's picture painted on the page (D-UI-14, P1): the ragged wash edge and its pooled rim as two alpha masks, @2x and @3x of the 386 × 428 pt frame → `App/Assets.xcassets/wash-edge.imageset`, `wash-rim.imageset`; a port of the mock-ups' `edges.py` (seed 3), deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_wash_recess.py](watercolor-art/build_wash_recess.py) | Home's picture sunk into the pad along its wash edge (D-UI-15 v3): two alpha masks, light and dark, @2x and @3x of the frame → `App/Assets.xcassets/wash-recess-shadow.imageset` (the walls' shadow inside the top and left; in dark also an all-round soft inner edge, D-UI-17) and `wash-recess-lip.imageset` (the lit lower-right lip), tinted in the app by `recess-shadow` and `recess-lip`; a port of the yellow-pad mock's `src/depth.py` (its light @2x matches the mock's pixel for pixel), `--params` retunes it; deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [watercolor-art/build_paper_art.py](watercolor-art/build_paper_art.py) | The aged pad's static art (D-UI-15 v3), light and dark, @2x and @3x → `App/Assets.xcassets/piece-ambient.imageset` (the cards' ambient shadow, a 9-slice alpha mask; its geometry is `NotebookPieceStyle`'s) and `paper-grain.imageset` (the pad's 240-pt grain tile); ports of the mock's `src/depth.py` and `src/paper.py` (their @2x match the mock's pixel for pixel); deterministic (needs `numpy`, `Pillow`; run with `python3 -I`) | Any |
| [figure-rig/](figure-rig/) | The walking figure's rig (`Sources/FigureRig`, D-UI-13): `intake.py DELIVERY [--figure ID]` takes the illustrator's layered art (a PSD or layer PNGs, cut by the parts lab's `tools/extract_psd.py`; it replaced `rig-assets/import_psd.py`, removed on 12 November 2026), clips and postures into the app in one command, `intake.py --check` checks that everything regenerates as committed; `gen_art.py [--lab <dir>] [--check]` writes `FigureRigArt.swift` from the parts lab's art (boxes, landmarks, painted cells; standard library only, `python3 -I`); `export_lab_poses.js` exports the lab's golden poses for `FigureRigTests` (Playwright with Chromium); `app-probe/run.sh check \| measure \| export` builds the app's pure figure code (`RigPoseSource` and its neighbours in SceneRendering) in a scratch package outside the repository and checks the adapter, measures strips and pose time, or exports the app's poses; `ci-tests.sh [--small-stack]` runs FigureRig's and SceneEngine's tests in a lean scratch package (`--small-stack`: with the 512 KB thread stacks of Apple platforms, as CI runs them: `.github/workflows/figure-linux.yml`); `measure-device.sh` measures the figure on an iPhone connected to the Mac (Instruments traces from an optimized build, summarised by `measure_summary.py`); the README describes the rig | Any (`app-probe`, `ci-tests.sh`: a Swift toolchain; `measure-device.sh`: macOS with Xcode and an iPhone) |
| [widget-bake/](widget-bake/) | Research, step 2 of the widget animation plan (`docs/plans/2026-11-02-widget-animation-plan.md`): `bake.sh [--install]` bakes the production figure (poses from the app's own code via `probe/probe.sh`, drawn with the illustrator's parts) into timer-font banks for a moving Home Screen widget (plan A: transparent figure tiles; plan B: the MVP's opaque stack), checks seams, feet, bounds, transparency, fonts, lane timers, budget and reproducibility, writes a manifest, and with `--install` puts representative banks into `examples/widget-animation-mvp/Banks`; `Adapter/linux-probe.sh` tests the adapter from `SceneParameters` to a bank against the real SceneEngine; nothing in the app uses that bake (`docs/research/2026-11-04-widget-bake.md`). `bake.sh --film` bakes what the app's widget plays, the film of [widget-film/](widget-film/), checks it and puts it into the app | Any (a Swift toolchain; Python 3 for a scratch virtual environment with Pillow, numpy and fontTools) |
| [widget-film/](widget-film/) | The one film the Home Screen widget plays the person from (1 January 2027, D-UI-35): `score/`, what the person does tenth by tenth, drafted by `compose.py` under `rules.py`; `check.py` measures its joins, its ground and its shoes, `chapters.py` draws it off the Mac; `small_acts.py` and the modules beside it make the small acts out of the drawings there are. `fonts.py bake` turns the film into fonts whose letters are pictures and into the table `drawn-film.json`, `phone.py` reads them back as a phone does and holds them against the film, and `fonts.py install` puts them into the app ([handoffs/widget-film.md](../docs/handoffs/widget-film.md), [handoffs/widget-film-fonts.md](../docs/handoffs/widget-film-fonts.md)) | Linux or Mac, in the bake's pinned environment (Pillow with WebP, numpy, fontTools); `phone.py` needs HarfBuzz |
| [drawn-home/](drawn-home/) | `pack.py` (1 December 2026, D-UI-23): packs the drawn figure's frames for the scene Home from the sources the widget's bake reads (the eight age packs, played at 15 fps); `pack.py check` checks the packed frames against those sources ([handoffs/drawn-home.md](../docs/handoffs/drawn-home.md)) | Linux or Mac, in the bake's pinned environment (`tools/check.sh` runs the check) |
| [coast/](coast/) | `bake.py` (25 December 2026): `bake` makes the coast the scene Home walks along (`App/Coast/`: the bay, the dunes, the path and the grass by day, by night and pale, the Recovery page's one road that steepens, the table the app draws by) and the small set of the Home Screen widget in which he lives (`Widget/Coast/`, held to 1.2 MB and to 4.6 MB decoded for one light) from the four strips in `source/`; `check` compares both folders with them. Where the art comes from: [source/PROVENANCE.md](coast/source/PROVENANCE.md) | Linux or Mac, in the bake's pinned environment (`tools/check.sh` runs the check) |
| [drawn-moves/](drawn-moves/) | `moves.json`, the one table of the drawn figure's idle moves (2 December 2026), and `moves.py`, its reader and checks; the app's scheduler and the widget's idle cycles are composed from it ([README](drawn-moves/README.md)) | Linux or Mac |
| [figure-frames/ingest/](figure-frames/ingest/) | `matte.py` (with `fflib.py`): a figure on a plain background becomes the figure with a soft alpha; the widget bake's generation kit mattes its clips with it (`widget-bake/generation/lib/extract.py`) | Linux or Mac (Pillow, NumPy) |
| [widget-sim-check.sh](widget-sim-check.sh) | The drawn widgets' simulator check (18 November 2026): a simulator of its own with the status bar pinned, the Internal build, one UI test that places both drawn widgets, then the screenshots' analysis (`widget-sim-check/`: in phase, first frames, memory), then a second UI test that touches him (D-UI-31) and, until he can look at whoever touches him in the same moment, a third that tries what a touch may show at once, in twelve kinds (`THE LOOK TAKEN APART ...`, for information; its lines and its sheet go with a passed check too); its verdict goes to the work branch by itself (`mac-report.sh`), and with a failed one what there is to look at: the contact sheets, the pictures round each touch, where the memory is (`memory.py regions`), how large the timelines are that the system keeps drawn (`memory.py archives`), the widget's log | Mac |
| [mac-build-lock.sh](mac-build-lock.sh) | One Longroad build at a time on the Mac (27 November 2026): the scripts that build take this lock before anything else | Mac, called by the round, the upload and the widget check |
| [mac-build-volume.sh](mac-build-volume.sh) | The build cache volume on Roger's T7 ("Longroad Build"), mounted and readable before a script uses it (28 November 2026) | Mac, called by the same scripts |
| [mac-stay-awake.sh](mac-stay-awake.sh) | Keeps the Mac fully awake while a build runs (30 November 2026): `caffeinate -i` alone does not hold a dark wake | Mac, called by the same scripts |
| [mac-disk-room.sh](mac-disk-room.sh) | Room on the Mac's own disk before a script builds (25 November 2026): with too little, clears the caches a round may clear, else stops with what to free | Mac, called by the same scripts |
| [mac-report.sh](mac-report.sh) | What a step on the Mac leaves on the work branch by itself (19 December 2026): the step's outcome and the Mac's state (the checkout, a build that is running, the newest archives and log folders, the room) as the message of one empty commit, with the IDs and names taken out (a step that leaves an `evidence/` folder has it in the commit); also one line Roger can run alone ([below](#what-a-mac-step-leaves-on-the-branch-by-itself)); tests in `mac-report/tests/` | Mac, called by the round, the upload and the widget check, or alone |
| [mac-beta.sh](mac-beta.sh) | One line on Roger's Mac from the checks to the upload window, and on to the full round (28 December 2026): the round before an archive, the widget's simulator check, the Beta's archive with the Organizer open at it, and after Roger's Return the full round. A step that is not green keeps the terminal waiting for the fix on the branch, pulls it and goes on; what was green is not run again while nothing it builds has changed. `--full` runs the full round alone (below, and tests in `mac-beta/tests`) | Mac |
| [xcode-cloud.py](xcode-cloud.py) | Reads and starts Xcode Cloud builds through the App Store Connect API ([docs/xcode-cloud.md](../docs/xcode-cloud.md)); the key comes from the environment, never from the repository | Anywhere the key is set (standard library, Python 3.9) |

## Mac 上的验证

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

| 参数 | 作用 |
|---|---|
| `--slow` | 全量测试（`DV_SLOW_TESTS=1`）；合入 `main` 前要这一遍 |
| `--with-app` | 另编 app 与 widget（要 xcodegen），警告条数写进提交信息 |
| `--ui-tests` | 另在模拟器上跑 `LongroadUITests`（含 `--with-app`）；截图缩小后带回 `docs/ui-screenshots/`. Then `NotebookFitTests` again on an iPhone 17 Pro Max at its own width, with its pictures (`fit_*`, 30 November 2026). Each simulator's status bar is pinned at 9:41 for its pass, and a new picture that shows the same as the committed one within rendering noise gets the committed bytes back (`tools/screenshot-diff/`, 6 December 2026): a round adds to the history only the pictures that changed, and the commit message lists them. A test that is red for nothing but the simulator not having started the app in time runs once more, alone (`tools/ui-again/`, 30 December 2026); what comes out then counts, and the summary names it |
| `--full-audit` | Roger's full check ("全员检查", implies `--ui-tests`): also the 18 accessibility audits added on 8 November 2026 (about 10 more minutes; exports `TEST_RUNNER_DV_FULL_AUDIT=1`), and `NotebookFitTests` in Chinese on every Notebook page (30 November 2026). Without it they are skipped with their reason. Only when Roger asks for it |
| `--skip-tests` / `--skip-replay` | 跳过测试 / 跳过终版回放（`--final` 四段，第 37 节，约 30–40 分钟） |
| `--long-runs` | Also what is asked once before a merge (28 December 2026, about 25 minutes): the experiment's simulations with 1,000 sequences, their tables in the result commit, and the replays on sleep regularity, compared with `docs/replay-results.md`, which stays as it is. `mac-beta.sh` asks for it after the green full round |
| `--compile-only` | Compile and stop (about 10 minutes): the package with its tests, the app and widget for the iOS Simulator in Debug and Release, the release harness check on Release; a "Mac compile check" result commit, exit status 1 when something did not compile. For a quick check before a full round or before merging a lane |
| `LONGROAD_LOG_ROOT=<dir>` | Where the rounds' log folders go (default `~/longroad-close-out-logs/`, one `<date>-<time>-<commit>/` per round, the newest 5 kept; `/tmp/longroad-close-out` links to the newest) |
| `LONGROAD_BRANCH=<分支>` | The branch to validate (default: the checked-out branch; `main` is refused). After its pull the script runs the branch's own copy |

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

## One line from the checks to the upload window

Since 28 December 2026 (`mac-beta.sh`). A branch that has never been on a Mac stops its first rounds, and each stop cost Roger
a paste. Now the line is pasted once:

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && tools/mac-beta.sh
```

- **The order:** `mac-close-out.sh --with-app --skip-replay`; `widget-sim-check.sh`; `testflight-upload.sh --archive-only`,
  which opens the Organizer at the Beta; then it waits for Roger's Return ("it is uploaded") and runs the full round, and
  after it, once green, `mac-close-out.sh --long-runs`; last the widget's check again, where the app has changed since.
- **A widget check that was red comes first of all when its fix is there**: it builds the Internal app itself, in about 12
  minutes, and while it is red no shipping build is made of a head its next fix will change again. The package's tests hold
  nothing of the widget's, so where they are due they run while the check's fix is on its way.
- **When a step is not green** it keeps the terminal and looks at the branch every 30 seconds. A push that can change the
  step's outcome brings it back: anything but papers for a round, the app or the check's own files for the widget's check,
  the app or the archive's scripts for the archive. For another run without a change, push a commit whose message has the
  line `Mac: run again`; Return in the terminal does the same.
- **Its memory is the branch**: the rounds' result commits and the steps' reports. The same line pasted again goes on where it
  stopped. After a fix to the tests alone no build is repeated, and after a fix to the app alone the package's tests are not.
- **A package that is made is kept** (since 29 December 2026). The archive goes to its upload whatever has come to the branch
  since, and once it is uploaded the full round is next: so fixes for the full round may be pushed while the archive waits for
  Roger. The next package is asked for by a commit whose message has the line `Mac: new package`; the line pasted after that
  begins with the checks again.
- **A package that comes before the tests** (since 30 December 2026): where the message that asks for it also has the line
  `Mac: tests later`, the widget's check comes first and the archive right after it, about half an hour in all and not an hour
  and a half. The tests, the four builds and the harness come with the full round after the upload. It is for a fault that only
  Roger's phone can judge. The archive's own script still builds the Beta and runs the harness on it. Never ask for a package
  that way that other people will get.
- **What a stopped round had found** (since 30 December 2026): after the widget's check it reads the newest log of UI tests on the
  T7. Where no result on the branch speaks of that round, it reports the red ones by name, and beside the report what each said
  and which tests took the longest (`docs/ui-screenshots/stopped-<round>/`). Once.
- **Red UI tests** run again alone first, about 20 minutes (the result commit names them on its line `Red UI tests:`, and
  `LONGROAD_UI_ONLY` takes them), and the whole suite, an hour and a half, only once they pass. More than 40 run with all.
- **What holds the Beta:** a red test, a build that fails, a finding of the release harness, a failed widget check (a package that
  comes before the tests: the last two). A warning does not; it holds the full round.
- It never uploads and never merges.

## What a Mac step leaves on the branch by itself

Since 19 December 2026 (`mac-report.sh`). Until then only a round that reached its last step pushed anything. The widget's
simulator check, the archive, and a round stopped in its first steps (the build lock, the T7's volume, a checkout that is not
clean, the disk's room) left their outcome on the terminal alone, and the cloud session learned it when Roger pasted the
terminal. On 17 and 18 December nothing was pasted: the record spoke for two days of an archive that had never been made
([docs/progress.md](../docs/progress.md), the night of 18 December).

| Step | What reaches the work branch |
|---|---|
| `mac-close-out.sh` | Its result commit, as before. A round that stops before that commit is pushed (a refused argument, a failed push and ^C included): a report with how far it got |
| `widget-sim-check.sh` | A report on every way out: the verdict line, or the step that failed. With a check that failed, the folder `docs/ui-screenshots/widget-sim-<date>-<time>-<commit>/` in the same commit: what it saw and measured |
| `testflight-upload.sh` | A report on every way out: what stopped it, or the archive's name and the row for `docs/release/builds.md`. An upload made by hand in the Organizer comes after the script has ended, so this report cannot see it; the next report shows what Xcode wrote into the archive |
| `mac-beta.sh` | What its steps leave (above); a report of its own when Roger presses Return after the upload (`upload`), and when it gave up waiting for a fix (`mac-beta`, exit status 4) |
| `mac-report.sh` alone | The Mac's state now, with no step |

- **The report** is the message of one empty commit, titled `docs(progress): Mac step report: <step>, exit status <N> (…)` or
  `docs(progress): Mac status report (…)`. It is made on the remote branch's head with git's plumbing, so the Mac's checkout,
  index and local branch are never touched: it cannot dirty the tree an archive is built from and cannot conflict. The Mac's
  branch is then one commit behind, and the next `git pull --rebase` brings it level. A report commit counts in the commit
  count like any other, so a build made after one has a higher number.
- **The line for Roger**, when a command's outcome is not known. It needs no pull, runs the remote branch's copy of the script
  and works on a checkout that is behind or not clean:

  ```sh
  cd ~/Longroad && git fetch origin && git show origin/<work branch>:tools/mac-report.sh | bash
  ```

- **What a step leaves to be looked at** (28 December 2026): the files of `<log folder>/evidence/`, at most 24 and 4 MB, pictures
  and texts with plain names only, the texts with the IDs taken out like the message. They go into the report's commit, under
  `docs/ui-screenshots/<the log folder's name>/`, through an index of their own: the Mac's checkout never sees them until its
  next pull. Take the folder out again once it has been read.
- **What it never holds.** The repository is public. The team ID, the App Store Connect key and issuer IDs, signing
  identities, e-mail addresses, the home folder's name, UUIDs, device identifiers and a key file's name are taken out of
  every line. In an archive's distribution record, the value of a key that names a person, an account, a team, an
  identifier or a signing item is not shown. A path the Mac's head does not hold (untracked, or new in the index) is given
  by its folder and its kind, never by its name. Git's own error text is never put into a report, and no key file is read.
- **A report is a help, not a condition.** One that cannot be made or pushed changes neither the step's exit status nor
  anything on the Mac. `LONGROAD_NO_REPORT=1` turns the report off; `tools/mac-report.sh --print` prints it and pushes
  nothing. Nothing goes to `main`.
- **A report that cannot be pushed is printed instead**, between two rules, with the IDs taken out as in a pushed one. The
  last lines on the terminal say why, in words Roger can act on, and ask for the part between the rules to be pasted: one
  paste hands over what the push would have.
  - The kind of the failure is read from git's words, which are not shown: they can hold the remote's address. A login that
    may not push names the remedy (`gh auth switch --user Roger1of1`: more than one account is signed in on the Mac). The
    others: the network, a branch that moved at every try, a push the remote refuses, a branch or a repository the remote
    does not have, no committer identity. For a failure of no known kind, git's first two lines are shown with every
    address taken out.
  - A push is tried three times at most (the branch can move, a network can come back). A failure that a second try cannot
    change is tried once. A fetch the network fails is asked once more before the report is written.
  - When the IDs cannot be taken out (`sed` itself fails), nothing of the report is shown or pushed: only `sed`'s own
    complaint, which names the pattern's line.
  - A script that stops by itself (a mistake in it that `set -u` catches, a signal) says what it was doing and what bash
    said last.
- **The report shows its own trouble.** What the Mac's tools wrote to their error stream while the report was gathered is a
  part of it ("What the Mac's tools complained of", eight lines at most, usually absent). The script runs its tools in the
  `C` locale: in a UTF-8 one, macOS's `cut`, `sed` and `tr` stop at a line that is not UTF-8, and a build's log can hold
  one. Logs are searched as text whatever bytes they hold (`grep -a`).
- **Not yet seen on a Mac** (written and tested on Linux, with stand-ins for the Mac's tools and a bare repository for the
  remote, on bash 5 and on the bash 3.2 that macOS ships): the names of an archive's `Info.plist` keys and the layout of its
  distribution record are what the first real report will show, and its "complained of" part is where a tool of macOS that
  differs from Linux's will show.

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

## 云端 Linux 自查

```sh
tools/linux-check/setup-swift.sh                      # 一次：从 mirror.gcr.io 取官方 swift:6.2 镜像的工具链层（按摘要校验）
tools/linux-check/run.sh                              # 全部；或 --filter InsightsTests
LINUX_CHECK_DIR=<目录> tools/linux-check/run.sh       # 换工作树位置（默认 /tmp/longroad-linux-check）
python3 -I tools/linux-check/typecheck-time.py package  # after a run: the slow type-check guard alone (run.sh runs it)
python3 -I tools/linux-check/typecheck-time.py package --expression-ms 300 --function-ms 1000  # the slowest, for measuring
```

`run.sh` 先核对 Field Notebook 记号的生成物（`notebook-icons/build.py --check`，有出入即停），再把当前工作区同步进一个独立工作树，换上 `Package.swift.linux`（Ingestion 只收 import 纯包的文件；
HealthKitSource 配 `os-shim/` 的 `os.Logger` 替身; since 9 November 2026 Storage's index step and its SQLite tests with the system SQLite,
which `sqlite3-shim/` names `SQLite3` as the SDKs do, when libsqlite3-dev's header is installed），编译、跑测试，最后打印失败的测试名。Every failure counts: since TS-4
(1 November 2026) the bitwise fingerprint tests carry a glibc value beside the macOS one (the macOS value stays the authority),
so the run is expected to be fully green (`docs/architecture.md`, sections 6 and 7).

A whole run goes side by side (29 December 2026): `run-tests.py` gives each test target a process of its own, as many at once as
there are processors, and fails when a target did not run every test it has. The tests take 4 minutes where one process took 22, and
the run about 7 to 10 with the build and the guard below. `DV_SLOW_TESTS=1` before it takes the slow tests in. With arguments it is
one `swift test` with them.

Slow type-checks (12 November 2026): after the build, `run.sh` runs `typecheck-time.py package`, which type-checks every module
of the Linux package again (SwiftPM's own commands, with `-typecheck` and the frontend's timing warnings) and fails the run on any
expression over 2 s or function body over 6 s of type-checking, printed as `path:line:column  <ms>  <what>`, slowest first. The
Mac's type checker rejects what Linux's accepts slowly (the round on `78226561` stopped on an expression Linux took 10.7 s over):
break a reported expression into explicitly typed steps. It adds about 1.5 minutes; `LINUX_CHECK_TYPECHECK_TIME=0` skips it for
a quick filtered run, never before a Mac round. `app-typecheck/run-all.sh` applies the same limits to the App, Widget, UITests and
the Mac-only code. Limits and measurements: `docs/architecture.md`, section 7.

## 真实数据核对（`lr-inspect`）

把手机上 app 的库拷到这台 Mac，在真实历史上跑一遍引擎，出一份 Markdown 核对报告。**数据只在本机处理**：拷贝落在本地临时目录，
`lr-inspect` 先再拷一份临时副本才打开（原始拷贝一个字节不动），报告写标准输出。

```sh
# 1. 手机连上这台 Mac、解锁；先把 Longroad 从后台划掉（拷到的 -wal 与主文件才是同一时刻的快照）。
tools/pull-device-store.sh                 # 自动选第一台可用 iPhone；-d <设备> 指定设备，-o <目录> 指定目标（新的或空的目录）
# 2. 出报告（release 构建：生产校准预算 10⁴ 条 AR(1) 路径，debug 构建慢十几倍）
swift run -c release lr-inspect <上一步打印的目录> > report.md
# 3. 用完删掉（里面是健康数据）
rm -rf <那个目录> report.md
```

- 拷的是 App Group `group.com.longroad.app` 下的 `VitalsStore/`（`default.store` 与 `-wal` / `-shm` / `schema-version`），连同
  `Library/Preferences/group.com.longroad.app.plist`（假日区域、换设备日期、VO2 max 校准）。拷不到 `-wal` 也能读，只是最后一次 checkpoint
  之后的写入会丢，报告头里提示。设置页没选区域时手机跟随 iPhone 的地区，Mac 读不到：默认取这台 Mac 的地区，不同时加 `--region <XX>`。
- 档案（性别、年龄）与种子默认取库里的引擎快照；手机上还没跑过引擎时用 `--sex male|female --age <年>` 给。`lr-inspect --help` 列出全部选项
  （`--simulations` 调小校准预算只为快速试跑，报告里标「非生产值」；`--no-sweep` 跳过最慢的预报常量扫描）。
- 报告各节：数据覆盖；第 0 项 WHOOP 周期模型方向；引擎全量重放（逐日坡度档、急性判定、CUSUM、SWC、降级）；特征分布对照冷启动先验；
  基准年龄；精神预报与敏感度；降级直方图；第 8 节 SRI 与漏戴；第 9 节急性刻度诊断；第 10 节周期相位与门控；第 11 节跨源偏移；
  第 12 节数据产品分布（haze、置信、显示档、准备度解释、「有点不对劲」、个人实验、感觉打卡一致率）；第 13 节 Apple 夜间来源。只列比例、计数与样本数。
  Section 14, Apple night quality in shadow (DQ-1): per rule, the nights it would change and by how much (differences and
  multipliers, no values), and the tier changes from a second full replay with the shadow's values (one per rule set that
  changes a row, at most four). Section 16, unlabelled level shifts in shadow (RD-2): per series (sleeping RHR; ln RMSSD or
  ln SDNN) the nights used and skipped, the restarts and the changepoint alarms (date, direction, change start, size in SDs),
  each with the tier and the long-term layer's reports in the 56 nights after it (no values). Read it alone with
  `sed -n '/^## 16\. /,/^## 17\. /p' report.md`. Section 17, the figure's daily age in shadow (rule A, adopted on 10 November
  2026; `docs/field-validation.md` item 82): the shipped rule (`Insights.DailyFigureAge`) over section 3's replay, the last 90
  days as a strip of levels (one character a day), the count of each level, the change rate, the run lengths, how and why each
  level was decided, and per day the score's parts (heart, sleep length, bedtime, steps) in SDs of the person's own normal, beside
  the levels the phone recorded at its own settlements (no values). Read it alone with `sed -n '/^## 17\. /,$p' report.md`.
- 报告逻辑在 `Sources/InspectCore`（有测试），`Sources/lr-inspect` 只做参数解析与打印；两者都不进 app / widget。
