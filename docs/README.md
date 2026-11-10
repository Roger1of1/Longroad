# 文档索引

| 文档 | 内容 | 状态 |
|---|---|---|
| [specs/2026-09-12-dual-wearable-health-app-design.md](specs/2026-09-12-dual-wearable-health-app-design.md) | 设计规格：目标与非目标、数据源、状态模型、年龄、变化检测与通知、动作、实验、画面、架构、降级、测试、参数总表（第 15 节）、证据薄弱处的诚实清单（第 16 节）、路线图 | 现行，唯一的真相来源 |
| [architecture.md](architecture.md) | 代码分层、数据流、存储、版本与确定性、平台边界、扩展指南 | 现行 |
| [schemas/](schemas/README.md) | The formats a person's data leaves the phone in (TS-5, 2 November 2026): JSON Schemas (draft 2020-12) for the backup envelope and the wellness export, column contracts for the wellness CSV and WHOOP's journal CSV, the encrypted container's layout, one committed sample per format version; tests validate the production encoders against them | Current; a format change updates it in the same commit |
| [progress.md](progress.md) | 现状、任务结果、仍有效的 owner 裁定、阻断、下一步、Mac 验证 | 现行，每一步都更新 |
| [field-validation.md](field-validation.md) | 实机验证清单（第 0–55 项）与记录表 | 现行 |
| [replay-results.md](replay-results.md) | 误报率与检出回放的正式数字（macOS；各节节首写着生成命令） | 生成物，按节标记替换 |
| [replay-previews-linux.md](replay-previews-linux.md) | 回放的 Linux 预览（非正式，已与正式回放逐数核对） | 记录 |
| [working-with-roger.md](working-with-roger.md) | Roger's preferences and working habits, product taste in Roger's words, the Mac-round routine, the move to a new Claude account (26 October 2026) | Current; add new preferences |
| [privacy-policy.md](privacy-policy.md) | 隐私政策（与 app 内 `PrivacyPolicyContent` 逐字一致，测试比对） | 现行 |
| [ui-screenshots/](ui-screenshots/) | Mac 收口脚本带回的最新截图（UI 测试的合成数据） | 每轮替换 |

## UI 设计（Field Notebook 已实施，待 Mac 验证后合入；美术另轨进行中）

| 文档 | 内容 |
|---|---|
| [specs/ui-design-decisions.md](specs/ui-design-decisions.md) | UI 决定 D-UI-1…11：美术参照与路线、人物动画、app 内读数、Field Notebook 风格、实施前 12 个回答与实施缺省、app 图标 |
| [specs/ui-scene-elements.md](specs/ui-scene-elements.md) | 画面元素总表：每个元素的含义、背后算法、更新节奏、缺数据画法（按代码核对） |
| [specs/ui-mocks/index.html](specs/ui-mocks/index.html) | Field Notebook 全屏英文样稿（浏览器打开）与图标生成脚本（`ui-mocks/src/`） |
| [plans/2026-10-08-ui-animation-plan.md](plans/2026-10-08-ui-animation-plan.md) | 人物动画实施说明书（手绘零件 + 代码骨骼与网格变形） |
| [plans/2026-10-09-ui-notebook-handoff.md](plans/2026-10-09-ui-notebook-handoff.md) | 把灰盒 UI 替换为 Field Notebook 的实施交接（未决问题 2026-10-09 已答，见 D-UI-10） |
| [research/2026-10-07-ui-art-pipeline.md](research/2026-10-07-ui-art-pipeline.md) | 手绘画风怎么做：同类作品、技术栈、试稿评分表、版权 |
| [ui-artist/](ui-artist/) | 给画师的说明页 |
| [artifacts/](artifacts/README.md) | Copies of the claude.ai pages (style lab, Home directions, icon rounds, art briefs) saved before the first Claude account closed |

## Animation implementation handoff

| Document | Contents |
| --- | --- |
| [handoffs/figure-animation.md](handoffs/figure-animation.md) | English handoff for the figure's motion (branch `claude/animation-main`: `claude/animation` with `main` merged in, one clip player): the walk (variant C), the Swift rig and renderer, the clip format, player and action editor, the illustrator's step 2 parts, commands, open questions and the improvement backlog |
| [handoffs/widget-animation.md](handoffs/widget-animation.md) | English handoff for Claude: timer/font animation, source modification points, required visual variations, integration boundary and measured limitations |
| [../examples/widget-animation-mvp/](../examples/widget-animation-mvp/) | Standalone iPhone app and widget with reproducible layered 2D frame generation, bundled fonts, attribution and playback measurements |

## plans/：阶段计划（都已做完）

每份计划含任务、全局约束与裁定表；代码注释里的 `R-P<阶段>-…` 编号在这里查。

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
| [2026-10-22-lp4-scene-axes-design.md](plans/2026-10-22-lp4-scene-axes-design.md) | LP4 design (proposal, not adopted): separate slope and spirit inputs, current energy as the spirit source, additive contracts, migration steps A–C, decisions LP4-D1–D16 |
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
| [2026-11-10-figure-daily-age-design.md](plans/2026-11-10-figure-daily-age-design.md) | The figure's daily age (proposal, not adopted): each morning's child / middle / old level from last night's heart, sleep and yesterday's steps against the person's own normal, ranked among the person's own last 56 days; overrides, when it is set, the playful line and week strip, where it would live (Insights, `FigureAgeLevel` for the figure resolver), the spec sections it would change, the lab simulation (`--daily-age`, section 43) and ten questions for Roger |
| [2026-11-10-picture-combinations-plan.md](plans/2026-11-10-picture-combinations-plan.md) | Picture combinations, as many as the science supports (approved for the plan on 10 November 2026; nothing built): spirit from current energy (LP4 Step C), a downhill, one time scale per part of the picture, and the pinned rules to revisit (R1–R7), with how variety and sense are measured |
| [2026-11-10-picture-combinations-preregistration.md](plans/2026-11-10-picture-combinations-preregistration.md) | Draft awaiting Roger's approval (nothing run): the picture's combinations. A, a downhill (Go held 3 / 5 / 7 mornings, or the 7-day ln rMSSD 1 / 1.5 / 2 half-widths above the band, each with and without a behaviour gate; 5–10% of mornings, never on strain); B, the daily age's heart reference (today's t−21…t−7, the last 7 nights, half-way; lower mutual information with the slope, face validity kept); C, the strain day (forced old, or scored never a child); the common yardstick (coverage, independence, the sense table); the lab's instruments, `--picture-combinations`, section 44 |

## release/：上架

| 文档 | 内容 |
|---|---|
| [app-store-submission.md](release/app-store-submission.md) | App Store Connect 的材料与上架前人工清单 |
| [xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md) | 升级 Xcode 27 的步骤与真机耗电测量 |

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

## history/：已结束的记录

代码注释里的「承接清单」指阶段 2 / 3 的两份。

| 文档 | 内容 |
|---|---|
| [phase2-carryover.md](history/phase2-carryover.md) | 阶段 1 审查留到阶段 2 的发现 |
| [phase3-carryover.md](history/phase3-carryover.md) | 阶段 2 审查留到阶段 3 的发现 |
| [b4-whoop-terms-decision.md](history/b4-whoop-terms-decision.md) | WHOOP API 条款的选项与决定（B4，已解除） |
| [whoop-developer-inquiry-draft.md](history/whoop-developer-inquiry-draft.md) | 给 WHOOP 开发者支持的询问信（已发出） |
