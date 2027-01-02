# 文档索引

| 文档 | 内容 | 状态 |
|---|---|---|
| [specs/2026-09-12-dual-wearable-health-app-design.md](specs/2026-09-12-dual-wearable-health-app-design.md) | 设计规格：目标与非目标、数据源、状态模型、年龄、变化检测与通知、动作、实验、画面、架构、降级、测试、参数总表（第 15 节）、证据薄弱处的诚实清单（第 16 节）、路线图 | 现行，唯一的真相来源 |
| [architecture.md](architecture.md) | 代码分层、数据流、存储、版本与确定性、平台边界、扩展指南 | 现行 |
| [schemas/](schemas/README.md) | The formats a person's data leaves the phone in (TS-5, 2 November 2026): JSON Schemas (draft 2020-12) for the backup envelope and the wellness export, column contracts for the wellness CSV and WHOOP's journal CSV, the encrypted container's layout, one committed sample per format version; tests validate the production encoders against them | Current; a format change updates it in the same commit |
| [progress.md](progress.md) | The current state on one page (the work branch and `main`, builds and checks, owner to-dos and decisions, the pricing baseline, blockers, next steps), then the last two weeks' entries | Current; updated with every step |
| [history/progress-before-2026-11-06.md](history/progress-before-2026-11-06.md) | progress.md's entries before 6 November 2026 and its old sections 1, 2, 5 and 6, moved verbatim on 19 November 2026 | Record |
| [history/progress-2026-11-06-to-2026-11-20.md](history/progress-2026-11-06-to-2026-11-20.md) | progress.md's entries from 6 to 20 November 2026, moved verbatim on 5 December 2026 | Record |
| [history/progress-2026-11-21-to-2026-12-03.md](history/progress-2026-11-21-to-2026-12-03.md) | progress.md's entries from 21 November to 3 December 2026, moved verbatim on 18 December 2026 | Record |
| [history/progress-2026-12-04-to-2026-12-07.md](history/progress-2026-12-04-to-2026-12-07.md) | progress.md's entries from 4 to 7 December 2026, moved verbatim on 28 December 2026 | Record |
| [handoffs/2026-11-20-review-guide.md](handoffs/2026-11-20-review-guide.md) | The way in to the work branch for an outside review: the areas, the latest validation, the branches not merged | Current |
| [handoffs/clear-first-minute.md](handoffs/clear-first-minute.md) | Hand-over of `claude/clear-first-minute` (D-UI-25, D-UI-26): what changes for a person, the eight lanes and their notes, the rules a later change must keep, what the Mac round and the phone have to show | Current, being completed |
| [handoffs/coast-and-pages.md](handoffs/coast-and-pages.md) | Hand-over of `claude/coast-and-pages` (D-UI-27 to D-UI-29): the coast that moves with the steps, the pages that open in plain words, Home as clear as it was; what every other branch on GitHub holds that the app does not | Current, being completed |
| [handoffs/quiet-home.md](handoffs/quiet-home.md) | Home as the picture alone (D-UI-30, 26 December 2026): no words, no buttons; the quick note behind the pencil, and Details with what moved there (the day's sentence, Settings, the focus timer) | Current |
| [handoffs/widget-film-engine.md](handoffs/widget-film-engine.md) | The Home Screen widget since January 2027 (D-UI-35, D-UI-36), the way in to it: the engine that plays one long film for each age, his day and its moments, the touch, the change of the person, what a phone that draws less gets, what the simulator's check looks at. What the film shows: [handoffs/widget-film.md](handoffs/widget-film.md); the fonts and the table it is baked into: [handoffs/widget-film-fonts.md](handoffs/widget-film-fonts.md) | Current |
| [handoffs/living-widget.md](handoffs/living-widget.md) | The Home Screen widget from 26 December 2026 until the film (D-UI-31; every build since the 28th, D-UI-34): a picture without words, what he does through the day, how he answers a touch, the files, the bake, the checks, what a phone has to show | Current |
| [handoffs/living-actions.md](handoffs/living-actions.md) | Forty-three new actions for the person in the widget (`claude/living-actions-in`, 26 December 2026): what they are, how they were made, what is weak, the checks. In since 28 December 2026, about 18:50 | Current |
| [handoffs/soft-sky.md](handoffs/soft-sky.md) | The sun, the clouds, the rain and the moon in the coast's paint (D-UI-32, 26 December 2026; every build): how they are drawn, placed and moved, and the checks | Current |
| [reviews/2026-12-26-living-widget.md](reviews/2026-12-26-living-widget.md) | An independent review of the widget somebody lives in: seven faults, what a person would have seen, how each was mended, and what only a phone can say | Current |
| [reviews/2026-12-26-coast-and-pages.md](reviews/2026-12-26-coast-and-pages.md) | Two independent readers on the moving coast and on the pages behind a touch: 23 findings and what was done about each | Current |
| [handoffs/2026-11-24-ui-plan.md](handoffs/2026-11-24-ui-plan.md) | Hand-over of the UI plan branch `claude/ui-plan` to the work branch's session: what it holds, what the next Mac round and a phone must show, what is open | Current |
| [reviews/](reviews/) | The outside review of 19 November 2026 and what was done about each item, one note per lane (`2026-11-20-fixes-*.md`) | Record |
| [field-validation.md](field-validation.md) | 实机验证清单（第 0–83 项）与记录表 | 现行 |
| [replay-results.md](replay-results.md) | 误报率与检出回放的正式数字（macOS；各节节首写着生成命令） | 生成物，按节标记替换 |
| [replay-previews-linux.md](replay-previews-linux.md) | 回放的 Linux 预览（非正式，已与正式回放逐数核对） | 记录 |
| [working-with-roger.md](working-with-roger.md) | Roger's preferences and working habits, product taste in Roger's words, the Mac-round routine, the move to a new Claude account (26 October 2026) | Current; add new preferences |
| [privacy-policy.md](privacy-policy.md) | 隐私政策（与 app 内 `PrivacyPolicyContent` 逐字一致，测试比对） | 现行 |
| [ui-screenshots/](ui-screenshots/) | Mac 收口脚本带回的最新截图（UI 测试的合成数据）; since 6 December 2026 a picture that did not change keeps its committed bytes (`tools/screenshot-diff/`) | 每轮替换 |

## UI design (the Field Notebook is in `main` since 26 October 2026; product v3 on the work branch since 17 November)

| 文档 | 内容 |
|---|---|
| [specs/ui-design-decisions.md](specs/ui-design-decisions.md) | UI decisions D-UI-1 to D-UI-36: the art's references and route, the figure's animation, the readouts, the Field Notebook style, the implementation answers, the app icon, the UI refresh, the watercolor picture, Home clarity, the yellow pad, cards everywhere, the animation's triggers, the light through the day, art direction v2, product v3 (D-UI-19), Roger's look at it (D-UI-20), the figure as drawn frames (D-UI-21), the layout explains instead of secondary text (D-UI-22), the moving coast (D-UI-27), pages that open in plain words (D-UI-28), Home as clear as it was (D-UI-29) |
| [specs/notebook-motion.md](specs/notebook-motion.md) | The Field Notebook's motion (11 November 2026, D-UI-18): paint breathes, ink writes once, paper settles, stamps press, hero numbers settle, one opening; Reduce Motion and the UI tests' still mode; what the Mac round must check |
| [specs/ui-scene-elements.md](specs/ui-scene-elements.md) | 画面元素总表：每个元素的含义、背后算法、更新节奏、缺数据画法（按代码核对） |
| [specs/ui-mocks/index.html](specs/ui-mocks/index.html) | Field Notebook 全屏英文样稿（浏览器打开）与图标生成脚本（`ui-mocks/src/`） |
| [plans/2026-10-08-ui-animation-plan.md](plans/2026-10-08-ui-animation-plan.md) | 人物动画实施说明书（手绘零件 + 代码骨骼与网格变形） |
| [plans/2026-10-09-ui-notebook-handoff.md](plans/2026-10-09-ui-notebook-handoff.md) | 把灰盒 UI 替换为 Field Notebook 的实施交接（未决问题 2026-10-09 已答，见 D-UI-10） |
| [plans/2026-11-13-product-v3.md](plans/2026-11-13-product-v3.md) | Product v3 (D-UI-19, D-UI-20): the scene as Home, the Notebook hub underneath, the metric pages, the calm figure; built on `claude/product-v3`, merged into the work branch on 17 November 2026. The Notebook is in every build (Roger, 19 November 2026); the scene Home too since 28 December 2026 (D-UI-34; Internal and Beta alone before). Prototype: [specs/ui-mocks/product-v3/](specs/ui-mocks/product-v3/) |
| [plans/2026-11-21-ui-plan.md](plans/2026-11-21-ui-plan.md) | The UI plan (21 November 2026): twelve changes after the outside look at the screens, with Roger's decisions: the scene Home as the only Home, the first day, the moving widget, the scene Home's composition and the Notebook handle, no confidence wording, and the small ones; in progress on `claude/ui-plan` |
| [plans/2026-11-16-figure-drawn-frames-plan.md](plans/2026-11-16-figure-drawn-frames-plan.md) | The figure as drawn frames (D-UI-21): the illustrator's painting for the look, the rig for the motion, a model repainting whole frames; the prototype's plan and what a new outfit may cost |
| [plans/2026-11-24-action-packs-matrix.md](plans/2026-11-24-action-packs-matrix.md) | The figure's action packs by age, slope and weather, decided by Roger on 23 November 2026 and not built: one channel per variable, the slope and weather layers, the matrix, which cells the widget's drawn clips cover first, what the illustrator paints, and an outline for the implementation plan; on `claude/action-packs-matrix`. Media: [specs/ui-mocks/action-packs/](specs/ui-mocks/action-packs/README.md) |
| [plans/2026-12-25-focus-first-stretch.md](plans/2026-12-25-focus-first-stretch.md) | The focus button names its minutes (25 December 2026): a session's first stretch has the day's own length and is no longer drawn (Experiment 1.3.0, `rhythm-2x2-v2`); what that costs the personal comparison, and the simulations' set-up, written before they were run |
| [plans/2027-01-02-smooth-motion.md](plans/2027-01-02-smooth-motion.md) | How the person on the widget is to move (Roger, 2 January 2027: "僵硬诡异"): whole takes at thirty pictures a second, what is out until it is drawn whole, and the experiment that asks the simulator whether one text can be the whole film | In work; a film for Roger first |
| [plans/2027-01-01-widget-film.md](plans/2027-01-01-widget-film.md) | One film for the person on the Home Screen (D-UI-35; Roger, 1 January 2027): one long film for each age in a font that reads hours, minutes and seconds, the ground that goes with the steps, a played change of the person; the table between the bake and the widget, budgets, checks | Current; in the app since Roger's yes on 2 January 2027 |
| [plans/2027-01-01-acts-by-reason.md](plans/2027-01-01-acts-by-reason.md) | What the person on the widget does and why (D-UI-36): small scenes with their cause in them, for each age and for the day's moments; what is out; how three critics and a blind reader sieved them; the sources | Current; Roger's yes to the film on 2 January 2027 |
| [plans/2027-01-01-new-acts-proposal.md](plans/2027-01-01-new-acts-proposal.md) | A list of 24 new acts for the widget, and how they would be made | Withdrawn (Roger, 1 January 2027); kept for the lesson |
| [plans/2026-12-26-picture-alone-and-living-widget.md](plans/2026-12-26-picture-alone-and-living-widget.md) | The picture alone, a softer sky and somebody who lives in the widget (D-UI-30 to D-UI-32; Roger, 26 December 2026): Home without words, the sky's paint, the living widget and its actions; it wins over the two plans before it where it speaks of Home, the sky or the widget |
| [plans/2026-12-25-coast-and-pages.md](plans/2026-12-25-coast-and-pages.md) | The coast that moves with his steps, pages that answer first in plain words, Home as it was (D-UI-27 to D-UI-29; Roger, 25 December 2026): layers, measures, light, words of every page; the sample it follows is in [specs/ui-mocks/coast/](specs/ui-mocks/coast/README.md) |
| [plans/2026-12-24-clear-first-minute.md](plans/2026-12-24-clear-first-minute.md) | A clear first minute (D-UI-25; Roger, 24 December 2026): the picture labelled in the foot card and answering a touch, a sample day as the first screen, body age open with one number and a new formula, the widget with a sentence and an answer to a tap; every word, size and state, the lanes, the dates to 15 January 2027 and five questions for Roger; being built on `claude/clear-first-minute` |
| [specs/ui-mocks/paywall-v2/](specs/ui-mocks/paywall-v2/README.md) | A clickable demo of paying for Longroad on the pricing baseline (three plans, Apple only at launch; the web route from an ad for later), both languages, with screenshots; a mock, nothing adopted |
| [plans/2026-10-26-home-clarity-plan.md](plans/2026-10-26-home-clarity-plan.md) | Home clarity (D-UI-14): the implementation plan for a clear public Home and a hand-made notebook layer one tap deeper (done, 26 October 2026) |
| [research/2026-10-07-ui-art-pipeline.md](research/2026-10-07-ui-art-pipeline.md) | 手绘画风怎么做：同类作品、技术栈、试稿评分表、版权 |
| [ui-artist/](ui-artist/) | 给画师的说明页 |
| [artifacts/](artifacts/README.md) | Copies of the claude.ai pages (style lab, Home directions, icon rounds, art briefs) saved before the first Claude account closed |

## Animation implementation handoff

| Document | Contents |
| --- | --- |
| [handoffs/figure-animation.md](handoffs/figure-animation.md) | English handoff for the figure's motion: the clip player (the app's only one), the walk, the run, the ground seat, Home's lively figure and its trigger tables, dropping in new animation, efficiency and CI, open questions and the backlog |
| [handoffs/characters.md](handoffs/characters.md) | Other ages and builds on the same rig: from the illustrator's drawing (named layers or an unnamed Procreate export) to a body that ships; the grown-up and his coat, the older man's cane, the TEST-ONLY bodies, which body the day's age draws, known limits |
| [handoffs/prompt-to-motion.md](handoffs/prompt-to-motion.md) | Making and changing the figure's actions from Roger's words: tune, make, compare and audit with the lab's tools and the repo skill `figure-motion` |
| [handoffs/widget-animation.md](handoffs/widget-animation.md) | History since 26 December 2026: how the drawn-figure Home Screen widget moved until then. Still worth reading for its lessons (timer fonts, relay lanes, hard edges, a timeline that never waits) and for the build whose widget does not move (`LONGROAD_STILL_WIDGET`). The widget as it is: [handoffs/living-widget.md](handoffs/living-widget.md) |
| [../examples/widget-animation-mvp/](../examples/widget-animation-mvp/) | The October 2026 sample the technique came from: a standalone iPhone app and widget with reproducible layered 2D frame generation, bundled fonts, attribution and playback measurements |

## plans/: the phase plans (all done), then designs, preregistrations and checklists

每份阶段计划含任务、全局约束与裁定表；代码注释里的 `R-P<阶段>-…` 编号在这里查。Each later row gives its document's status.

| 计划 | 阶段 |
|---|---|
| [2026-09-12-phase1-data-foundation.md](plans/2026-09-12-phase1-data-foundation.md) | 1 数据地基 |
| [2026-09-14-phase2-model-engine.md](plans/2026-09-14-phase2-model-engine.md) | 2 模型引擎 |
| [2026-09-18-phase3-scene-and-focus.md](plans/2026-09-18-phase3-scene-and-focus.md) | 3 场景与专注 |
| [2026-09-24-phase4-algorithms.md](plans/2026-09-24-phase4-algorithms.md) | 4 算法 |
| [2026-09-24-phase4b-action-engine.md](plans/2026-09-24-phase4b-action-engine.md) | 4b 动作引擎 |
| [2026-09-24-phase5-copy-en.md](plans/2026-09-24-phase5-copy-en.md) | 5 A 线：英文文案 |
| [2026-09-24-phase5-purchase-rights.md](plans/2026-09-24-phase5-purchase-rights.md) | 5 B 线：购买与数据权利 |
| [2026-09-24-phase5-ops-hardening.md](plans/2026-09-24-phase5-ops-hardening.md) | 5 C 线：运维加固 |
| [2026-09-24-phase6-graybox-ui.md](plans/2026-09-24-phase6-graybox-ui.md) | 6 灰盒 UI |
| [2026-09-25-phase7-algorithms-and-data.md](plans/2026-09-25-phase7-algorithms-and-data.md) | 7 算法与数据（第 6.2 节：预注册协议） |
| [2026-09-26-phase7-lane-i-apple-only.md](plans/2026-09-26-phase7-lane-i-apple-only.md) | 7 车道 I：只戴 Apple Watch |
| [2026-10-09-ui-notebook-handoff.md](plans/2026-10-09-ui-notebook-handoff.md) | UI：Field Notebook 实施交接（设计会话写） |
| [2026-10-10-ui-notebook-implementation.md](plans/2026-10-10-ui-notebook-implementation.md) | UI：Field Notebook 实施计划（第 0–6 步做完，第 7 步待 Mac 验证） |
| [2026-10-22-public-release-apple-watch-only.md](plans/2026-10-22-public-release-apple-watch-only.md) | Public release scope: Apple-Watch-only public build, WHOOP hidden through a compile-time variant; TestFlight internal + manual release flow (owner decision, 22 October 2026) |
| [2026-10-22-lp1-nap-aware-preregistration.md](plans/2026-10-22-lp1-nap-aware-preregistration.md) | LP1 preregistration: nap-aware sleep pressure and post-nap inertia (SceneEngine 3.8.0; written as 3.7.0 before LP2 took that number); objective, constraints, declared assumptions, macOS replay reading rule, and the 23 October review addenda |
| [2026-10-22-lp3-issued-forecast-evaluation.md](plans/2026-10-22-lp3-issued-forecast-evaluation.md) | LP3 pilot preregistration: the issued-forecast record (+60 min band per 30-minute slot), outcome responses (explicit energy answers), matching rule, baselines and metrics; amendments up to the 23 October integration |
| [2026-10-22-lp4-scene-axes-design.md](plans/2026-10-22-lp4-scene-axes-design.md) | LP4 design (Steps A and B built 30 October 2026, Step C on 10 November 2026 with Roger's go: the spirit follows current energy, SceneEngine 3.11.0): separate slope and spirit inputs, current energy as the spirit source, additive contracts, migration steps A–C, decisions LP4-D1–D16 |
| [2026-10-22-lp6-calibration-trial-protocol.md](plans/2026-10-22-lp6-calibration-trial-protocol.md) | LP6 protocol (proposal, not adopted): a bounded shadow trial of one personal threshold offset against the four-parameter calibration, decisions LP6-Q1–Q12 |
| [2026-10-31-lp6-trial-analysis.md](plans/2026-10-31-lp6-trial-analysis.md) | LP6 analysis code (ready, not run on real data): how to run the development and final analyses, what they report, and every reading the code fixes |
| [2026-10-30-behavior-week-sunday-night-preregistration.md](plans/2026-10-30-behavior-week-sunday-night-preregistration.md) | Preregistration (draft, awaiting Roger's approval): the weekly sleep-midpoint SD test keeps the finished week's Sunday night (`rows[0...t]` for that channel only); offline lab variant, budgets and decision rule, `--behavior-week` commands |
| [2026-10-30-swc-early-phase-cold-start-preregistration.md](plans/2026-10-30-swc-early-phase-cold-start-preregistration.md) | Preregistration (draft, awaiting Roger's approval): the SWC band's "first 8 weeks need ≥ 5 nights" rule restarts at a cold-start reset; 75-night outage scenario, T16 tier constraints, `--swc-early-phase` commands |
| [2026-11-02-dq1-apple-night-quality-shadow.md](plans/2026-11-02-dq1-apple-night-quality-shadow.md) | DQ-1 design note (shadow only, not adopted): Apple night quality gates (heart-rate coverage, SDNN sample count, RMSSD over asleep stages), their thresholds and sources, the one stored input, lr-inspect section 14 and its counterfactual tier |
| [2026-11-02-cy1-temperature-ovulation-shadow.md](plans/2026-11-02-cy1-temperature-ovulation-shadow.md) | CY-1 design note (shadow only, not adopted): a retrospective wrist-temperature shift detector beside the calendar LUTEAL window (0.2 °C over three nights, cycle days 8–25 scaled, the RHR fever guard), the per-user cycle RHR amplitude and its near-zero fall-back, lr-inspect section 15 with a counterfactual replay, the lab check, and the open calibration questions for CY-2 |
| [2026-11-02-ac1-external-comparators-preregistration.md](plans/2026-11-02-ac1-external-comparators-preregistration.md) | AC-1 preregistration (lab only, no adoption): a NightSignal-style arm and a Snyder-style CuSum arm reimplemented from the papers' Methods (assumptions A1–A12), the 32-cell grid, detection against alert rate at Longroad's budget, `--comparators` (replay section 38) |
| [2026-11-02-apple-acute-gap-preregistration.md](plans/2026-11-02-apple-acute-gap-preregistration.md) | Approved by Roger on 3 November 2026: closing the Apple Watch gap in the acute layer. The diagnosis behind it (`--acute-gap`, replay section 39), candidates C1–C7 on Apple nights only (a plain RHR rule, a route beside the confirmation, a sleeping-RHR co-gate, gate re-weighting, a baseline fallback window, the R0 multiplier, DQ-1's coverage gate), the matched-budget rule, holdout and fresh confirmation seeds |
| [2026-11-03-testflight-pilot.md](plans/2026-11-03-testflight-pilot.md) | TestFlight pilot of the Beta build (approved in principle on 3 November 2026): two testers to start, 4–6 weeks, operations, alert load, plausibility and real nights for the shadow sections; consent, weekly questions, the analysis on Roger's Mac; the tester guide is [release/pilot-tester-guide.md](release/pilot-tester-guide.md) |
| [2026-11-02-rd2-changepoint-shadow.md](plans/2026-11-02-rd2-changepoint-shadow.md) | RD-2 design note (shadow only, not adopted): Bayesian online changepoint detection (Adams & MacKay 2007) on sleeping RHR and the slope's nightly HRV, its declared hazard, prior, truncation and alarm rule, its relation to the labelled resets, the replay evaluation (`--level-shift`, section 41) and what a lane (c) promotion would need |
| [2026-11-10-figure-daily-age-design.md](plans/2026-11-10-figure-daily-age-design.md) | The figure's daily age (adopted on 10 November 2026, rule A; phase 1 in shadow on 10 November, phase 2 on screen on 11 November): each morning's child / middle / old level from last night's heart, sleep and yesterday's steps against the person's own normal, ranked among the person's own last 56 days; overrides, when it is set, the playful line and week strip, where it would live (Insights, `FigureAgeLevel` for the figure resolver), the spec sections it would change, the lab simulation (`--daily-age`, section 43) and ten questions for Roger |
| [2026-11-10-picture-combinations-plan.md](plans/2026-11-10-picture-combinations-plan.md) | Picture combinations, as many as the science supports (approved for the plan on 10 November 2026; LP4 Step C built that day): spirit from current energy (LP4 Step C), a downhill, one time scale per part of the picture, and the pinned rules to revisit (R1–R7), with how variety and sense are measured |
| [2026-11-10-picture-combinations-preregistration.md](plans/2026-11-10-picture-combinations-preregistration.md) | Approved by Roger on 11 November 2026 and previewed on Linux (replay section 44: no downhill, today's reference window and the strain override stay, nothing adopted; the Mac run next): the picture's combinations. A, a downhill (Go held 3 / 5 / 7 mornings, or the 7-day ln rMSSD 1 / 1.5 / 2 half-widths above the band, each with and without a behaviour gate; 5–10% of mornings, never on strain); B, the daily age's heart reference (today's t−21…t−7, the last 7 nights, half-way; lower mutual information with the slope, face validity kept); C, the strain day (forced old, or scored never a child); the common yardstick (coverage, independence, the sense table); the lab's instruments, `--picture-combinations`, section 44 |
| [2026-11-02-rd1-slope-tier-validation-targets.md](plans/2026-11-02-rd1-slope-tier-validation-targets.md) | Validation targets for RD-1's slope-tier probabilities, endpoint E3 (approved by Roger on 2 November 2026): the target, the references and the minimums `lr-inspect` section 12 applies |
| [2026-11-02-replay-realism-generator-preregistration.md](plans/2026-11-02-replay-realism-generator-preregistration.md) | TS-6 preregistration (approved by Roger on 2 November 2026): realism variants G1–G6 for the replay lab's synthetic users and the realism gate that decides them |
| [2026-11-02-widget-animation-plan.md](plans/2026-11-02-widget-animation-plan.md) | A moving figure in the Home Screen widget, in gates (approved with the rest on 4 November 2026; step 2, the bake, built as research: [widget bake](research/2026-11-04-widget-bake.md)). Since 17-19 November 2026 the drawn-figure prototype plays in the Internal and Beta builds, gate 0 skipped at Roger's request: [handoffs/widget-animation.md](handoffs/widget-animation.md) |
| [2026-11-20-subscription-analytics-plan.md](plans/2026-11-20-subscription-analytics-plan.md) | Proposal: a yearly subscription (the pricing baseline: CLAUDE.md), StoreKit 2 at launch, RevenueCat and web checkout with the ads, opt-in PostHog; the costs, privacy and legal, and nine decisions for Roger (revised after the outside review of 19 November 2026) |
| [2026-11-03-gpu-mesh-p3-checklist.md](plans/2026-11-03-gpu-mesh-p3-checklist.md) | GPU mesh phase P3: the checklist that compares the Metal path (`-DVFigureRenderer metal`) with the `Canvas` path on Roger's Mac and then his phone (a checklist; it changes no code) |

## release/：上架

| 文档 | 内容 |
|---|---|
| [app-store-submission.md](release/app-store-submission.md) | App Store Connect 的材料与上架前人工清单 |
| [xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md) | 升级 Xcode 27 的步骤与真机耗电测量 |
| [builds.md](release/builds.md) | Every build uploaded to App Store Connect, one row each (`tools/generate-project.sh` reads its floor) |
| [pilot-tester-guide.md](release/pilot-tester-guide.md) | The TestFlight pilot's tester guide, English and Chinese |
| [launch-kit.md](release/launch-kit.md) | What to say, post and print in the local round of January 2027: one sentence, thirty seconds, posts, a flyer, ten questions, and where each fact comes from |
| [launch-shot-list.md](release/launch-shot-list.md) | The launch videos, shot by shot: three of 25 seconds and a loop, to be filmed on 12 to 14 January 2027 with the exact public build |
| [public-test.md](release/public-test.md) | A public TestFlight link, at most 200 people (the owner's yes: 25 December 2026): the steps, the texts to paste, the limits and what App Review may object to |
| [xcode-cloud.md](xcode-cloud.md) | Xcode Cloud: the scheduled weekend build and test |

## research/：调研

| 文档 | 内容 |
|---|---|
| [01-六角度调研.md](research/01-六角度调研.md) | 支撑规格的文献与行业调研 |
| [02-对抗验证裁定.md](research/02-对抗验证裁定.md) | 对抗验证的裁定 |
| [03-补充裁定与完整性批评.md](research/03-补充裁定与完整性批评.md) | 补充裁定与完整性批评 |
| [04-补漏调研.md](research/04-补漏调研.md) | 补漏调研 |
| [2026-10-14-state-energy-algorithm-combinations.md](research/2026-10-14-state-energy-algorithm-combinations.md) | State/energy algorithm candidates, industry references, prototype findings, and prospective comparison protocol |
| [2026-10-14-scientific-algorithm-foundations.md](research/2026-10-14-scientific-algorithm-foundations.md) | Mathematical foundations, source mapping, assumptions, and production/candidate distinctions |
| [2026-10-14-state-energy-research-handoff.md](plans/2026-10-14-state-energy-research-handoff.md) | Claude resumption entry point, owner requirements, completed research, and next engineering work |
| [2026-10-22-widget-animation-feasibility.md](research/2026-10-22-widget-animation-feasibility.md) | Timer-font widget animation: how it works, font and memory numbers, energy and App Review risk, fit with D-UI decisions, sloped-rig prototype, adapter design, options and decisions for Roger |
| [2026-10-22-lp5-quality-freshness-audit.md](research/2026-10-22-lp5-quality-freshness-audit.md) | LP5 end-to-end quality and freshness audit: scenario x stage evidence table, gaps G1-G10 with minimal proposed fixes (G7 fixed in the series and the slope chart; the rest not implemented) |
| [2026-09-24-us-pricing-research.md](research/2026-09-24-us-pricing-research.md) | 美国市场与同类 app 定价 |
| [2026-09-25-algorithm-audit.md](research/2026-09-25-algorithm-audit.md) | 算法审计（对照 2015–2026 文献） |
| [2026-09-25-user-needs.md](research/2026-09-25-user-needs.md) | 用户需求（美区评价、WHOOP 论坛、HCI 研究） |
| [2026-09-26-apple-watch-only.md](research/2026-09-26-apple-watch-only.md) | 车道 I 动工前的调研（HealthKit、数据层、引擎、Apple Watch 夜间数据） |
| [2026-10-09-notebook-ui-maps/](research/2026-10-09-notebook-ui-maps/) | Field Notebook UI 实施前的逐屏调研：五份样稿、现有代码、端口数据、图标与字体、文档改动，加完整性批评 |
| [2026-10-22-app-store-review-and-release.md](research/2026-10-22-app-store-review-and-release.md) | App Store review time and strictness, TestFlight and release options, new submission gates, and visibility of a new app; fact-checked against Apple's pages on 22 October 2026. Feeds the Apple-Watch-only release plan |
| [2026-11-01-replay-realism.md](research/2026-11-01-replay-realism.md) | TS-6: the replay lab's synthetic users against open wearable data (LifeSnaps, sleep-accel): variability, tails, missing-night runs, weekly rhythm and between-person spread, with candidate generator changes for a later preregistration. Checks realism, not engine validity |
| [2026-10-30-animation-tools-survey.md](research/2026-10-30-animation-tools-survey.md) | Open animation tools (DragonBones, Spine concepts, Rive, Godot, three.js, Theatre.js, OpenToonz, Synfig, Blender, Live2D, IK, secondary motion, video pose) for the action bench: what to adopt, ranked editor work, clip format v1.1 additions, licence limits |
| [2026-11-10-self-relative-audit.md](research/2026-11-10-self-relative-audit.md) | For the "relative to you" pitch (spec §1, picture-combinations plan R8): what every visible variable is compared with (own window, population norm or fixed number), its time scale and cold start; 26 self, 5 partly, 8 not; the pitch table and honest wording for body age, the road and the other fixed comparisons. Facts only, nothing proposed |
| [2026-10-30-update-latency.md](research/2026-10-30-update-latency.md) | Update latency: how long each signal takes from the body to the app's picture and the widgets, the causes, and what changed (30 October 2026) |
| [2026-10-31-two-year-performance.md](research/2026-10-31-two-year-performance.md) | Two years of nights: what a long-time user's phone computes, the hot spots, and three changes that leave every output byte as it was |
| [2026-11-01-backend-and-prediction-research.md](research/2026-11-01-backend-and-prediction-research.md) | Secure the store, then score every forecast: the backend and prediction research synthesis of 1 November 2026 (the ST, DQ, RD, CY, EV, TS, AC and PR recommendations) |
| [2026-11-01-wellness-wording-audit.md](research/2026-11-01-wellness-wording-audit.md) | PR-2: the wellness wording audit of every user-facing string (applied on 1 November 2026, decision 12) |
| [2026-11-01-eu-launch-regulatory.md](research/2026-11-01-eu-launch-regulatory.md) | PR-3, part 2: what EU law and Apple's EU rules require before Longroad launches on the EU storefronts |
| [2026-11-01-smooth-player-research.md](research/2026-11-01-smooth-player-research.md) | Smooth player: what the best animation runtimes do and what the figure's player should change (research only) |
| [2026-11-01-smoothness-baseline.md](research/2026-11-01-smoothness-baseline.md) | The action player's smoothness baseline: a measuring tool and its numbers over the clip library, before any change |
| [2026-11-01-smooth-core-changes.md](research/2026-11-01-smooth-core-changes.md) | Smooth player, core changes: the player items of the smooth-player research, built on `claude/smooth-core` |
| [2026-11-01-smooth-render-changes.md](research/2026-11-01-smooth-render-changes.md) | Smooth render: what changed for the figure's steadiness on screen (`claude/smooth-render`) |
| [2026-11-01-smooth-clip-variants.md](research/2026-11-01-smooth-clip-variants.md) | Clip variants for Roger to pick (adopted on 4 November 2026 but `pick_up_eye_half`) |
| [2026-11-01-gpu-mesh-and-pacing-plan.md](research/2026-11-01-gpu-mesh-and-pacing-plan.md) | The figure as GPU meshes and frame pacing from a display link: the plan, phases P0–P3 |
| [2026-11-02-mesh-p1.md](research/2026-11-02-mesh-p1.md) | GPU mesh phase P1: fixed meshes, pure and Linux-tested; nothing the app draws changed |
| [2026-11-03-mesh-p2.md](research/2026-11-03-mesh-p2.md) | GPU mesh phase P2: the Metal path behind the DEBUG switch `-DVFigureRenderer metal` |
| [2026-11-02-keypose-from-sketch.md](research/2026-11-02-keypose-from-sketch.md) | Key poses from the illustrator's sketch: fit the rig to a pencil sketch, deform, key (lab only) |
| [2026-11-02-widget-animation-limits.md](research/2026-11-02-widget-animation-limits.md) | How far a Home Screen widget can animate the watercolor figure (the timer-font technique re-checked) |
| [2026-11-04-widget-bake.md](research/2026-11-04-widget-bake.md) | The widget bake: the production figure as timer-font banks, step 2 of the widget animation plan (research; nothing in the app) |
| [2026-11-04-figure-alive.md](research/2026-11-04-figure-alive.md) | The figure alive: what Release plays in each posture since 4 November 2026 (the breath, the trigger table, nine clips adopted) |
| [2026-11-04-shoe-specks.md](research/2026-11-04-shoe-specks.md) | Shoe specks: paint torn off the shoes at push-off, and the fix (SceneRendering 3.9.0) |
| [2026-11-09-run-cycle.md](research/2026-11-09-run-cycle.md) | The run cycle: what the running figure does (the procedural run, the change of gait, the folds) |
| [2026-11-09-run-arms.md](research/2026-11-09-run-arms.md) | The run's arms: a pendulum against the legs (Roger: "跑步姿势的手臂摆动很不自然") |
| [2026-11-09-sit-ground.md](research/2026-11-09-sit-ground.md) | Sitting on the ground: resting and reading on Home's hillside, with the book |
| [2026-11-09-scarf-hair.md](research/2026-11-09-scarf-hair.md) | The scarf hangs, the hair stays with the head (Roger: "围巾动的很不自然，头发没必要动") |
| [2026-11-09-joint-lines.md](research/2026-11-09-joint-lines.md) | The joint lines: where the figure's parts join, softened in the part images |
| [2026-11-10-design-qa.md](research/2026-11-10-design-qa.md) | Design QA over every screen (10 November 2026): 23 findings, 18 fixed, the lead's nine decisions |
| [2026-11-10-picture-v2.md](research/2026-11-10-picture-v2.md) | Picture 2: the figure is the subject of Home's picture, its ground shadow, the sky's dissolve and the living sky (SceneRendering 3.20.0) |
| [2026-11-01-backend-prediction-improvements.md](research/2026-11-01-backend-prediction-improvements.md) | "Secure the store, then score every forecast": the report behind the 1 November synthesis (the SwiftData array columns first); committed on 19 November 2026 for the outside review; many items done since (progress says which) |
| [2026-11-14-option-d-prototype.md](research/2026-11-14-option-d-prototype.md) | Option D: generated parts for the reference boy (lab only), and the nine clips Roger then pruned |
| [2026-11-14-action-pruning.md](research/2026-11-14-action-pruning.md) | The action pruning: the library by body state and per-age packs (tired, never sad; nothing out of nowhere), its decisions and the lanes that built it |
| [2026-11-16-figure-drawn-frames.md](research/2026-11-16-figure-drawn-frames.md) | How comparable projects make AI frame-by-frame character animation: the research behind D-UI-21 |
| [2026-11-17-idle-animation-glanceable-pet.md](research/2026-11-17-idle-animation-glanceable-pet.md) | Idle animation for a glanceable companion: one caused gesture per five-second glance; committed on 19 November 2026 for the outside review |
| [2026-11-20-subscription-pricing-decisions.md](research/2026-11-20-subscription-pricing-decisions.md) | Market research for the subscription: price, trial, paywall, the web channel's real saving, the link-out rules by region, the merchant's duties and an LLC, the source of truth; eight decisions (Roger's pricing baseline differs on the trial) |
| [2026-12-24-first-time-user-test.md](research/2026-12-24-first-time-user-test.md) | What three simulated first-time users understood of the screens before D-UI-25, question by question; the test to repeat on the new screens |
| [2026-12-24-fitness-reference-check.md](research/2026-12-24-fitness-reference-check.md) | The FRIEND 2015 cardio-fitness medians for body age (AgeEngine 3.8.0), read twice from the paper's official copy; two more sources on the formula |
| [2026-11-14-sketch-to-animation.md](research/2026-11-14-sketch-to-animation.md) | From the illustrator's drawing to animation (research only): what the industry's rigs ask of the artist, the deformation and cartoon research and its fit under D-UI-2, the craft and how an AI reviews motion; Longroad's gaps (paint, derived, code), a prioritised delivery spec for the illustrator, a plan and a review protocol |

## history/：已结束的记录

代码注释里的「承接清单」指阶段 2 / 3 的两份。

| 文档 | 内容 |
|---|---|
| [phase2-carryover.md](history/phase2-carryover.md) | 阶段 1 审查留到阶段 2 的发现 |
| [phase3-carryover.md](history/phase3-carryover.md) | 阶段 2 审查留到阶段 3 的发现 |
| [b4-whoop-terms-decision.md](history/b4-whoop-terms-decision.md) | WHOOP API 条款的选项与决定（B4，已解除） |
| [whoop-developer-inquiry-draft.md](history/whoop-developer-inquiry-draft.md) | 给 WHOOP 开发者支持的询问信（已发出） |
