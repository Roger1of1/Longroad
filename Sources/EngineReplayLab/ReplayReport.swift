import Foundation
import ModelEngine

/// 把回放结果渲染成 Markdown（`docs/replay-results.md` 里两个标记之间的生成段）。只做排版与对照，不做任何统计之外的判断；
/// 原因分析与建议参数是人写的，放在标记之外，重跑命令不会覆盖。
public enum ReplayReport {

    /// 文档里的生成段。第 8 节是采纳门之前（ModelEngine 2.1.0）的回放，第 9 节是 2.2.0，第 10 节是 2.3.0，第 11 节是 2.7.0，第 12 节是 2.8.0，
    /// 第 13 节是 2.10.0，第 14 节是 2.11.0，都冻结：现行引擎已经复现不了它们（门、去月份项、R4 热夜的皮温不算、假日、硬件更换、δ 重选、冻结上限、
    /// 部分更新的修法、SWC 带每日 28 日滚动、长期层 ln rMSSD、它的调参先后进了引擎）。之后各节由各自的命令行开关写
    ///（`EngineReplayCLI/main.swift` 开头的用法），只给 `--preset full` / `holdout` 时写第 20.5 节。
    public enum Section: Sendable, CaseIterable {
        /// 第 8 节：2026-09-23，ModelEngine 2.1.0。只留作历史，命令行不再写它。
        case preAdoption
        /// 第 9 节：控制者 2026-09-24 采纳推荐组合之后的生产引擎（2.2.0）。只留作历史，命令行不再写它。
        case adopted
        /// 第 10 节：控制者 2026-09-24 按第 9.4 节采纳「R4 热夜的皮温不计入门」之后的生产引擎（2.3.0）。只留作历史，命令行不再写它。
        case r4Aligned
        /// 第 11 节：确认层冻结上限（控制者裁定 R4-5-1，2.7.0）——各 L 的引擎重跑与采纳后的生产引擎。只留作历史，命令行不再写它
        ///（它的睡眠 RHR 数字带着 `.regressionOnly` 的数值失效）。
        case freezeCap
        /// 第 12 节：`.regressionOnly` 部分更新改为限制增益的全矩阵 Joseph 形式（控制者裁定 R4-5-2，2.8.0 起）之后的生产引擎重跑。
        /// 只留作历史，命令行不再写它（它的 SWC 带是每 28 天以 60 日窗重算一次）。
        case partialUpdateFix
        /// 第 13 节：SWC 带建立后每天以最近 28 行重算（实地核对 1，裁定 R-F1，2.10.0 起）之后的生产引擎重跑。只留作历史，命令行不再写它
        ///（它的长期层没有 ln rMSSD）。
        case swcDailyRolling
        /// 第 14 节：长期层加 ln rMSSD（裁定 R-F2，2.11.0 起）之后的生产引擎重跑。只留作历史，命令行不再写它（它没有慢波动空跑与网格）。
        case hrvLongTerm
        /// 第 15 节：长期层 ln rMSSD 的调参（裁定 R-F3，2026-09-25）——慢波动空跑与四个旋钮的网格；生产引擎仍是 2.11.0 的设定。
        /// 只留作历史（阶段 6 人群）；`--preset rf3` 按同一构成在现行引擎上重跑（这一节是 2.11.0 的数字）。
        case hrvTuning
        /// 第 16 节：阶段 7 实验室人群上的现行基线（计划 Task 1、Task 2；调参种子，`--preset full`）。之后各任务的「现行」取自这里。
        /// 只留作历史（V₀ = 2.11.0），命令行不再写它。
        case p7Baseline
        /// 第 16 节的留出子表（`--preset holdout`，留出种子 20260926–28）。只留作历史。
        case p7BaselineHoldout
        /// 第 17 节：计划 Task 5 的跨源 RHR 个人偏移（`--cross-source`，调参种子；只有运行信息与 X 表的跨源行）。
        case p7CrossSource
        /// 第 17 节的留出子表（`--preset holdout --cross-source`）。
        case p7CrossSourceHoldout
        /// 第 18 节：计划 Task 6「SRI：覆盖感知与剂量曲线」的调参子表（`--preset full --sri-only`；只跑 SRI 通道、不跑引擎；
        /// 节号按合入先后分配，裁定 R-P7-A5）。
        case p7SRI
        /// 第 18 节的留出子表（`--preset holdout --sri-only`）。
        case p7SRIHoldout
        /// 第 19 节：协变量缺失的高斯边缘化（阶段 7 Task 14，裁定 R-P7-23）之后的生产引擎重跑（调参种子，`--preset full`）。
        /// 节号按合入先后，与并行车道的节同号时合入时重编（标记按任务号，不撞）。只留作历史（ModelEngine 2.12.0），命令行不再写它。
        case p7Covariates
        /// 第 19 节的留出子表（`--preset holdout`）。只留作历史（ModelEngine 2.12.0），命令行不再写它。
        case p7CovariatesHoldout
        /// 第 22 节：坡度档滞回（阶段 7 Task 16，裁定 R-P7-26，ModelEngine 2.13.0）之后的生产引擎重跑（调参种子），含 Z 表。
        /// 只留作历史：`--preset full` 现写第 20.5 节，`--preset smoke` 与 `embed` / `markdown` 的缺省节仍是它。
        /// 节号按合入先后（第 20 节归车道 C 的 T11、第 21 节预留给 T12，裁定 R-P7-H6）；标记按任务号，不撞。
        case p7Hysteresis
        /// 第 22 节的留出子表。只留作历史（`--preset holdout` 现写 20.5h.）。
        case p7HysteresisHoldout
        /// 第 20 节（第 17 节归车道 G 的 T5、第 18 节归车道 A 的 T6、第 19 节归车道 D 的 T14，裁定 R-P7-C10）：A3 预注册网格（AE 表，阶段 7 Task 10；`--acute-grid`）。引擎默认未改。
        case p7AcuteGrid
        /// 第 20.4 节：T11 第四轮（裁定 R-P7-C12；`--acute-round4`）——调参、留出与新种子三组上的 18 格与判定。
        case p7AcuteRound4
        /// 第 20.5 节：T11 采纳 A3 之后（Mac 分支上标 2.14.0，合入 main 时顺延为 ModelEngine 2.15.0）的生产引擎整段重跑，调参种子（`--preset full`；第 21 节预留给 T12）。
        case p7A3
        /// 第 20.5 节的留出子表（`--preset holdout`）。
        case p7A3Holdout
        /// 第 23 节（阶段 7 车道 I Task 29）：只戴 Apple Watch 的成对队列（引擎未改）——调参种子。只留作历史（ModelEngine 2.13.0 的「现行」），
        /// `--preset apple` 现写第 24 节。
        case p7AppleCohort
        /// 第 23 节的留出种子子表；`--preset apple-holdout`。只留作历史（ModelEngine 2.13.0 的「现行」），命令行不再写它。
        case p7AppleCohortHoldout
        /// 第 24 节（阶段 7 车道 I T33a，ModelEngine 2.14.0）：按夜间设备的结构修正之后的成对队列，含 AJ 验收表——调参种子；`--preset apple`。
        case p7AppleDevice
        /// 第 24 节的留出种子子表；`--preset apple-holdout`。
        case p7AppleDeviceHoldout
        /// 第 25 节（阶段 7 车道 I T33c，诊断，引擎未改）：Apple 口径测量层的消融——感染检出差距来自哪一样；`--preset apple-ablation`。
        case p7AppleAblation
        /// 第 26 节（阶段 7 车道 I T33d，预注册见车道 I 计划 T33d）：Apple 档案的呼吸率门网格与 AL 表——调参种子；`--preset apple-gate`。
        case p7AppleGate
        /// 第 26 节的留出种子子表；`--preset apple-gate-holdout`。
        case p7AppleGateHoldout
        /// 第 27 节（阶段 7 车道 I T37 的第一部分）：T11 采纳的急性层（ModelEngine 2.15.0）在 Apple 队列上复验，AG–AJ 加 AL——调参种子；`--preset apple-t37`。
        case p7AppleT37
        /// 第 27 节的留出种子子表；`--preset apple-t37-holdout`。
        case p7AppleT37Holdout
        /// 第 21 节的预注册网格（阶段 7 Task 12，V 表；`--menstrual-grid`）：现行对照、四个候选与 Q2 假设，调参种子上选、留出种子上确认。
        /// 第 21 节预留给本任务（裁定 R-P7-H6）；标记按任务号。T12 未采纳（没有可行格，裁定 R-P7-M10），没有生产引擎重跑的节；
        /// 采纳时再加 `replay-results-p7-12` / `-holdout` 两个标记。
        case p7MenstrualGrid
        /// 第 28 节：行为关联的检验（阶段 7 Task 25 的 AA 表检验部分，`--associations`，调参种子；只跑空跑）。
        case p7Associations
        /// 第 28 节的留出子表（`--preset holdout --associations`）。
        case p7AssociationsHoldout
        /// 第 29 节（车道 I T38，预注册见车道 I 计划 T38 节）：只有 SDNN 的表的坡度变体，AN 表——调参种子；`--preset apple-slope`。
        case p7AppleSlope
        /// 第 29 节的留出种子子表；`--preset apple-slope-holdout`。
        case p7AppleSlopeHoldout
        /// 第 30 节（阶段 7 Task 21，执行口径见计划 T21、裁定 R-P7-E45）：「有点不对劲」的 Y 表——调参种子；`--off-signal`。
        case p7OffSignal
        /// 第 30 节的留出子表（`--preset holdout --off-signal`）。
        case p7OffSignalHoldout
        /// 第 21 节 21.Q（阶段 7 Task 12 第二次预注册，裁定 R-P7-M13）：读得到健康 app 记录的 Q1–Q4 × 两档记录比例，选择种子上选、确认种子上确认；
        /// `--menstrual-grid-2`。
        case p7MenstrualRecords
        /// 第 31 节（阶段 7 Task 15，执行口径见计划 T15、裁定 R-P7-H8）：W2 表——调参种子；`--labels`。
        case p7Labels
        /// 第 31 节的留出子表（`--labels --preset holdout`）。
        case p7LabelsHoldout
        /// 第 30b 节（阶段 7 Task 21 第二次口径，裁定 R-P7-E46）：「有点不对劲」的 Y3 / Y4——调参种子；`--off-signal-2`。
        case p7OffSignal2
        /// 第 30b 节的留出种子子表（`--off-signal-2 --preset holdout`）。
        case p7OffSignal2Holdout
        /// 第 30b 节的新种子子表（`--off-signal-2 --preset fresh`，种子 20261001–03）。
        case p7OffSignal2Fresh
        /// 第 32 节（阶段 7 Task 17，执行口径见计划 T17、裁定 R-P7-H9）：长期层推断的 AC 表——调参种子；`--long-term-inference`。
        case p7LongTermInference
        /// 第 32 节的留出子表（`--long-term-inference --preset holdout --selected C<n>`）。
        case p7LongTermInferenceHoldout
        /// 第 33 节（阶段 7 Task 13，执行口径见计划 T13、裁定 R-P7-H10）：白天零步心率作门的第三通道，X2 / X3 表——调参种子；`--daytime-gate`。
        case p7DaytimeGate
        /// 第 33 节的留出子表（`--daytime-gate --preset holdout`）。
        case p7DaytimeGateHoldout
        /// 第 34 节（阶段 7 Task 18，执行口径见计划 T18、裁定 R-P7-H11）：心肺通道 AD 表的引擎部分与判定——调参种子；`--cardio`。
        case p7Cardio
        /// 第 34 节的留出子表（`--cardio --preset holdout`）。
        case p7CardioHoldout
        /// 第 35 节（车道 I T37 第二部分，裁定 R-P7-I23）：T16、T21 与第一部分之后的采纳在 Apple 队列上复验（`--preset apple-t37b`）。
        case p7AppleT37b
        /// 同上，留出种子（`--preset apple-t37b-holdout`）。
        case p7AppleT37bHoldout
        /// 第 36 节（车道 I T33b，裁定 R-P7-I24）：Apple 白天负荷的 L∅ / L0 / L1（`--preset apple-load`）。
        case p7AppleLoad
        /// 同上，留出种子（`--preset apple-load-holdout`）。
        case p7AppleLoadHoldout
        /// 第 37 节（阶段 7 Task 28 收口，执行口径 R-P7-H12）：终版引擎的全量回放（`--final --preset full`）。
        case p7Final
        /// 同上，留出种子（`--final --preset holdout`）。
        case p7FinalHoldout
        /// 同上，只戴 Apple Watch 的人群（`--final --preset apple`）。
        case p7FinalApple
        /// 同上，Apple 人群的留出种子（`--final --preset apple-holdout`）。
        case p7FinalAppleHoldout
        /// AC-1 (research report, 1 November 2026; preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`):
        /// Longroad's acute rule beside the NightSignal-style and CuSum comparator arms, tuning and holdout seeds in one section
        /// (`--comparators`). Numbered 38 by merge order; the marker follows the recommendation ID.
        case acComparators
        /// The Apple acute-gap diagnosis (2 November 2026, lab only; `AcuteGapDiagnostics`, `--acute-gap`): where Longroad's acute
        /// rule loses the infection clusters AC-1's matched NightSignal-style cell detects. Numbered 39 by merge order.
        case acAppleGap
        /// TS-6 realism variants (preregistration `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`,
        /// section 7; `--realism`): the variants that passed the realism gate beside production, tuning seeds (`full`), holdout
        /// seeds and the two Apple presets. Numbered 40 by merge order.
        case realism
        case realismHoldout
        case realismApple
        case realismAppleHoldout
        /// RD-2's changepoint shadow (2 November 2026, lab only; `LevelShiftEvaluation`, `--level-shift`): the shadow detector beside
        /// production on unlabelled steps injected into synthetic people's readings. Numbered 41 (40 is the TS-6 realism variants').
        case rd2LevelShift
        /// The Apple acute-gap grid (preregistration `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, approved by Roger on
        /// 3 November 2026; `AppleAcuteGapGrid`, `--apple-acute-gap`): the tuning seeds' cells and decision (`--preset full`), the
        /// confirmation on the holdout seeds (`holdout`) and on the fresh seeds (`apple-gap-fresh`). Numbered 42 (39–41 are taken).
        case appleAcuteGapGrid
        case appleAcuteGapHoldout
        case appleAcuteGapFresh
        /// The figure's daily age (10 November 2026, a design lane's preview, lab only; `DailyAgeEvaluation`, `--daily-age`; design
        /// note `docs/plans/2026-11-10-figure-daily-age-design.md`): a proposed daily level from the person's own normal over the
        /// synthetic people. Numbered 43.
        case dailyAge
        /// The picture-combinations preregistration (`docs/plans/2026-11-10-picture-combinations-preregistration.md`, a DRAFT
        /// awaiting Roger's approval; `PictureCombinationsEvaluation`, `--picture-combinations`): the downhill, the age's reference
        /// window and the strain day, with the common yardstick; tuning seeds select (`full`), holdout seeds confirm (`holdout`).
        /// Numbered 44. Not run before the approval.
        case pictureCombinations
        case pictureCombinationsHoldout

        public var beginMarker: String {
            switch self {
            case .preAdoption: "<!-- replay-results:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .adopted: "<!-- replay-results-adopted:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .r4Aligned: "<!-- replay-results-r4-aligned:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .freezeCap: "<!-- replay-results-freeze-cap:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .partialUpdateFix: "<!-- replay-results-partial-update:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .swcDailyRolling: "<!-- replay-results-swc-rolling:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .hrvLongTerm: "<!-- replay-results-hrv-longterm:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .hrvTuning: "<!-- replay-results-hrv-tuning:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Baseline: "<!-- replay-results-p7-2:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7BaselineHoldout: "<!-- replay-results-p7-2-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7CrossSource: "<!-- replay-results-p7-5:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7CrossSourceHoldout: "<!-- replay-results-p7-5-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7SRI: "<!-- replay-results-p7-6:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7SRIHoldout: "<!-- replay-results-p7-6-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Covariates: "<!-- replay-results-p7-14:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7CovariatesHoldout: "<!-- replay-results-p7-14-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Hysteresis: "<!-- replay-results-p7-16:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7HysteresisHoldout: "<!-- replay-results-p7-16-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AcuteGrid: "<!-- replay-results-p7-10:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AcuteRound4: "<!-- replay-results-p7-11-round4:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7A3: "<!-- replay-results-p7-11:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7A3Holdout: "<!-- replay-results-p7-11-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleCohort: "<!-- replay-results-p7-29:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleCohortHoldout: "<!-- replay-results-p7-29-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleDevice: "<!-- replay-results-p7-33:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleDeviceHoldout: "<!-- replay-results-p7-33-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleAblation: "<!-- replay-results-p7-33c:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleGate: "<!-- replay-results-p7-33d:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleGateHoldout: "<!-- replay-results-p7-33d-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleT37: "<!-- replay-results-p7-37:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleT37Holdout: "<!-- replay-results-p7-37-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7MenstrualGrid: "<!-- replay-results-p7-12-grid:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Associations: "<!-- replay-results-p7-25:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AssociationsHoldout: "<!-- replay-results-p7-25-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleSlope: "<!-- replay-results-p7-38:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleSlopeHoldout: "<!-- replay-results-p7-38-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7OffSignal: "<!-- replay-results-p7-21:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7OffSignalHoldout: "<!-- replay-results-p7-21-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7MenstrualRecords: "<!-- replay-results-p7-12-q:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Labels: "<!-- replay-results-p7-15:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7LabelsHoldout: "<!-- replay-results-p7-15-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7OffSignal2: "<!-- replay-results-p7-21b:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7OffSignal2Holdout: "<!-- replay-results-p7-21b-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7OffSignal2Fresh: "<!-- replay-results-p7-21b-fresh:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7LongTermInference: "<!-- replay-results-p7-17:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7LongTermInferenceHoldout: "<!-- replay-results-p7-17-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7DaytimeGate: "<!-- replay-results-p7-13:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7DaytimeGateHoldout: "<!-- replay-results-p7-13-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Cardio: "<!-- replay-results-p7-18:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7CardioHoldout: "<!-- replay-results-p7-18-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleT37b: "<!-- replay-results-p7-37b:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleT37bHoldout: "<!-- replay-results-p7-37b-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleLoad: "<!-- replay-results-p7-33b:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7AppleLoadHoldout: "<!-- replay-results-p7-33b-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7Final: "<!-- replay-results-p7-28:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7FinalHoldout: "<!-- replay-results-p7-28-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7FinalApple: "<!-- replay-results-p7-28-apple:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .p7FinalAppleHoldout: "<!-- replay-results-p7-28-apple-holdout:begin 本段由 EngineReplayCLI 生成，勿手改 -->"
            case .acComparators: "<!-- replay-results-ac1:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .acAppleGap: "<!-- replay-results-apple-acute-gap:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .realism: "<!-- replay-results-realism:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .realismHoldout: "<!-- replay-results-realism-holdout:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .realismApple: "<!-- replay-results-realism-apple:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .realismAppleHoldout:
                "<!-- replay-results-realism-apple-holdout:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .rd2LevelShift: "<!-- replay-results-rd2:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .appleAcuteGapGrid: "<!-- replay-results-apple-acute-gap-grid:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .appleAcuteGapHoldout:
                "<!-- replay-results-apple-acute-gap-holdout:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .appleAcuteGapFresh: "<!-- replay-results-apple-acute-gap-fresh:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .dailyAge: "<!-- replay-results-daily-age:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .pictureCombinations:
                "<!-- replay-results-picture-combinations:begin generated by EngineReplayCLI; do not edit by hand -->"
            case .pictureCombinationsHoldout:
                "<!-- replay-results-picture-combinations-holdout:begin generated by EngineReplayCLI; do not edit by hand -->"
            }
        }

        public var endMarker: String {
            switch self {
            case .preAdoption: "<!-- replay-results:end -->"
            case .adopted: "<!-- replay-results-adopted:end -->"
            case .r4Aligned: "<!-- replay-results-r4-aligned:end -->"
            case .freezeCap: "<!-- replay-results-freeze-cap:end -->"
            case .partialUpdateFix: "<!-- replay-results-partial-update:end -->"
            case .swcDailyRolling: "<!-- replay-results-swc-rolling:end -->"
            case .hrvLongTerm: "<!-- replay-results-hrv-longterm:end -->"
            case .hrvTuning: "<!-- replay-results-hrv-tuning:end -->"
            case .p7Baseline: "<!-- replay-results-p7-2:end -->"
            case .p7BaselineHoldout: "<!-- replay-results-p7-2-holdout:end -->"
            case .p7CrossSource: "<!-- replay-results-p7-5:end -->"
            case .p7CrossSourceHoldout: "<!-- replay-results-p7-5-holdout:end -->"
            case .p7SRI: "<!-- replay-results-p7-6:end -->"
            case .p7SRIHoldout: "<!-- replay-results-p7-6-holdout:end -->"
            case .p7Covariates: "<!-- replay-results-p7-14:end -->"
            case .p7CovariatesHoldout: "<!-- replay-results-p7-14-holdout:end -->"
            case .p7Hysteresis: "<!-- replay-results-p7-16:end -->"
            case .p7HysteresisHoldout: "<!-- replay-results-p7-16-holdout:end -->"
            case .p7AcuteGrid: "<!-- replay-results-p7-10:end -->"
            case .p7AcuteRound4: "<!-- replay-results-p7-11-round4:end -->"
            case .p7A3: "<!-- replay-results-p7-11:end -->"
            case .p7A3Holdout: "<!-- replay-results-p7-11-holdout:end -->"
            case .p7AppleCohort: "<!-- replay-results-p7-29:end -->"
            case .p7AppleCohortHoldout: "<!-- replay-results-p7-29-holdout:end -->"
            case .p7AppleDevice: "<!-- replay-results-p7-33:end -->"
            case .p7AppleDeviceHoldout: "<!-- replay-results-p7-33-holdout:end -->"
            case .p7AppleAblation: "<!-- replay-results-p7-33c:end -->"
            case .p7AppleGate: "<!-- replay-results-p7-33d:end -->"
            case .p7AppleGateHoldout: "<!-- replay-results-p7-33d-holdout:end -->"
            case .p7AppleT37: "<!-- replay-results-p7-37:end -->"
            case .p7AppleT37Holdout: "<!-- replay-results-p7-37-holdout:end -->"
            case .p7MenstrualGrid: "<!-- replay-results-p7-12-grid:end -->"
            case .p7Associations: "<!-- replay-results-p7-25:end -->"
            case .p7AssociationsHoldout: "<!-- replay-results-p7-25-holdout:end -->"
            case .p7AppleSlope: "<!-- replay-results-p7-38:end -->"
            case .p7AppleSlopeHoldout: "<!-- replay-results-p7-38-holdout:end -->"
            case .p7OffSignal: "<!-- replay-results-p7-21:end -->"
            case .p7OffSignalHoldout: "<!-- replay-results-p7-21-holdout:end -->"
            case .p7MenstrualRecords: "<!-- replay-results-p7-12-q:end -->"
            case .p7Labels: "<!-- replay-results-p7-15:end -->"
            case .p7LabelsHoldout: "<!-- replay-results-p7-15-holdout:end -->"
            case .p7OffSignal2: "<!-- replay-results-p7-21b:end -->"
            case .p7OffSignal2Holdout: "<!-- replay-results-p7-21b-holdout:end -->"
            case .p7OffSignal2Fresh: "<!-- replay-results-p7-21b-fresh:end -->"
            case .p7LongTermInference: "<!-- replay-results-p7-17:end -->"
            case .p7LongTermInferenceHoldout: "<!-- replay-results-p7-17-holdout:end -->"
            case .p7DaytimeGate: "<!-- replay-results-p7-13:end -->"
            case .p7DaytimeGateHoldout: "<!-- replay-results-p7-13-holdout:end -->"
            case .p7Cardio: "<!-- replay-results-p7-18:end -->"
            case .p7CardioHoldout: "<!-- replay-results-p7-18-holdout:end -->"
            case .p7AppleT37b: "<!-- replay-results-p7-37b:end -->"
            case .p7AppleT37bHoldout: "<!-- replay-results-p7-37b-holdout:end -->"
            case .p7AppleLoad: "<!-- replay-results-p7-33b:end -->"
            case .p7AppleLoadHoldout: "<!-- replay-results-p7-33b-holdout:end -->"
            case .p7Final: "<!-- replay-results-p7-28:end -->"
            case .p7FinalHoldout: "<!-- replay-results-p7-28-holdout:end -->"
            case .p7FinalApple: "<!-- replay-results-p7-28-apple:end -->"
            case .p7FinalAppleHoldout: "<!-- replay-results-p7-28-apple-holdout:end -->"
            case .acComparators: "<!-- replay-results-ac1:end -->"
            case .acAppleGap: "<!-- replay-results-apple-acute-gap:end -->"
            case .realism: "<!-- replay-results-realism:end -->"
            case .realismHoldout: "<!-- replay-results-realism-holdout:end -->"
            case .realismApple: "<!-- replay-results-realism-apple:end -->"
            case .realismAppleHoldout: "<!-- replay-results-realism-apple-holdout:end -->"
            case .rd2LevelShift: "<!-- replay-results-rd2:end -->"
            case .appleAcuteGapGrid: "<!-- replay-results-apple-acute-gap-grid:end -->"
            case .appleAcuteGapHoldout: "<!-- replay-results-apple-acute-gap-holdout:end -->"
            case .appleAcuteGapFresh: "<!-- replay-results-apple-acute-gap-fresh:end -->"
            case .dailyAge: "<!-- replay-results-daily-age:end -->"
            case .pictureCombinations: "<!-- replay-results-picture-combinations:end -->"
            case .pictureCombinationsHoldout: "<!-- replay-results-picture-combinations-holdout:end -->"
            }
        }

        /// 生成段里小标题的前缀：第 9 节写成「9.A.」…、第 10 节「10.A.」…、第 11 节「11.A.」…、第 12 节「12.A.」…、第 13 节「13.A.」…、
        /// 第 14 节「14.A.」…、第 15 节「15.A.」…，与第 8 节的「A.」…分开。第 16 节调参种子「16.A.」…、留出种子「16h.A.」…；
        /// 第 17 节（Task 5）「17.A.」「17.X.」与「17h.A.」「17h.X.」；第 18 节（Task 6，SRI）「18.A.」…与「18h.A.」…；
        /// 第 19 节（Task 14）「19.A.」… / 「19h.A.」…；第 22 节（Task 16）「22.A.」… / 「22h.A.」…。
        public var headingPrefix: String {
            switch self {
            case .preAdoption: ""
            case .adopted: "9."
            case .r4Aligned: "10."
            case .freezeCap: "11."
            case .partialUpdateFix: "12."
            case .swcDailyRolling: "13."
            case .hrvLongTerm: "14."
            case .hrvTuning: "15."
            case .p7Baseline: "16."
            case .p7BaselineHoldout: "16h."
            case .p7CrossSource: "17."
            case .p7CrossSourceHoldout: "17h."
            case .p7SRI: "18."
            case .p7SRIHoldout: "18h."
            case .p7Covariates: "19."
            case .p7CovariatesHoldout: "19h."
            case .p7Hysteresis: "22."
            case .p7HysteresisHoldout: "22h."
            case .p7AcuteGrid: "20."
            case .p7AcuteRound4: "20.4."
            case .p7A3: "20.5."
            case .p7A3Holdout: "20.5h."
            case .p7AppleCohort: "23."
            case .p7AppleCohortHoldout: "23h."
            case .p7AppleDevice: "24."
            case .p7AppleDeviceHoldout: "24h."
            case .p7AppleAblation: "25."
            case .p7AppleGate: "26."
            case .p7AppleGateHoldout: "26h."
            case .p7AppleT37: "27."
            case .p7AppleT37Holdout: "27h."
            case .p7MenstrualGrid: "21.G."
            case .p7Associations: "28."
            case .p7AssociationsHoldout: "28h."
            case .p7AppleSlope: "29."
            case .p7AppleSlopeHoldout: "29h."
            case .p7OffSignal: "30."
            case .p7OffSignalHoldout: "30h."
            case .p7MenstrualRecords: "21.Q."
            case .p7Labels: "31."
            case .p7LabelsHoldout: "31h."
            case .p7OffSignal2: "30b."
            case .p7OffSignal2Holdout: "30bh."
            case .p7OffSignal2Fresh: "30bf."
            case .p7LongTermInference: "32."
            case .p7LongTermInferenceHoldout: "32h."
            case .p7DaytimeGate: "33."
            case .p7DaytimeGateHoldout: "33h."
            case .p7Cardio: "34."
            case .p7CardioHoldout: "34h."
            case .p7AppleT37b: "35."
            case .p7AppleT37bHoldout: "35h."
            case .p7AppleLoad: "36."
            case .p7AppleLoadHoldout: "36h."
            case .p7Final: "37."
            case .p7FinalHoldout: "37h."
            case .p7FinalApple: "37a."
            case .p7FinalAppleHoldout: "37ah."
            case .acComparators: "38."
            case .acAppleGap: "39."
            case .realism: "40."
            case .realismHoldout: "40h."
            case .realismApple: "40a."
            case .realismAppleHoldout: "40ah."
            case .rd2LevelShift: "41."
            case .appleAcuteGapGrid: "42."
            case .appleAcuteGapHoldout: "42h."
            case .appleAcuteGapFresh: "42f."
            case .dailyAge: "43."
            case .pictureCombinations: "44."
            case .pictureCombinationsHoldout: "44h."
            }
        }

        /// 给生成段的 `### ` 小标题加本节的前缀（`headingPrefix`）；前缀为空时原样返回。
        func prefixingHeadings(_ text: String) -> String {
            headingPrefix.isEmpty ? text : text.replacingOccurrences(of: "### ", with: "### \(headingPrefix)")
        }
    }

    /// 把生成段嵌进文档：有该节的标记就替换两个标记之间的内容，没有就追加在末尾。别的节的标记与内容不动。
    public static func embed(_ generated: String, into document: String, section: Section = .p7Hysteresis) -> String {
        guard let begin = document.range(of: section.beginMarker),
              let end = document.range(of: section.endMarker, range: begin.upperBound..<document.endIndex) else {
            return document + (document.hasSuffix("\n") ? "\n" : "\n\n") + section.beginMarker + "\n" + generated
                + section.endMarker + "\n"
        }
        return String(document[..<begin.upperBound]) + "\n" + generated + String(document[end.lowerBound...])
    }

    public static func markdown(_ results: ReplayResults, command: String, section: Section = .p7Hysteresis) -> String {
        let out = sections(results, command: command)
        return section.prefixingHeadings(out)
    }

    static func sections(_ results: ReplayResults, command: String) -> String {
        var out = ""
        out += runInfo(results, command: command)
        out += verdicts(results)
        out += nullScenarios(results)
        out += subgroups(results)
        out += findingBreakdown(results)
        out += redCauses(results)
        out += effects(results)
        out += acuteVariants(results)
        out += longTermVariants(results)
        out += behaviorVariants(results)
        out += bundles(results)
        out += freezeCapVariants(results)
        out += freezeCapProtection(results)
        out += freezeCapIntact(results)
        out += featureOutages(results)
        out += slopeTiers(results)
        out += hrvBand(results)
        out += hrvLongTermDetection(results)
        out += hrvAcuteInteraction(results)
        out += hrvVariants(results)
        // 裁定 R-F3 的慢波动幅度与网格（第 15 节的 U–X）：只在配了网格时（`--preset rf3`）出现。阶段 7 的完整版不跑网格，
        // U 起的字母归阶段 7 的新表（计划第 6.1 节；裁定 R-P7-42）。
        if !results.configuration.hrvTuningGrid.isEmpty {
            out += hrvWander(results)
            out += hrvTuningGrid(results)
            out += hrvTuningFrontier(results, deduplicated: false)
            out += hrvTuningFrontier(results, deduplicated: true, count: 5)
        }
        if results.configuration.population == .phase7 {
            out += sriChannel(results)
            out += cyclePhases(results)
            out += confounders(results)
            out += daytimeHeart(results)
            out += behaviorTruth(results)
            out += acuteDiagnostics(results)
            out += cardio(results)
            out += covariateMarginalization(results)
            out += tierPolicies(results)
        }
        return out
    }

    // MARK: - 运行信息

    static func runInfo(_ results: ReplayResults, command: String) -> String {
        let configuration = results.configuration
        let days = results.outcomes.reduce(0) { $0 + $1.days }
        let null = results.nullTally()
        let seeds = configuration.populationSeeds.map(String.init).joined(separator: "、")
        return """
        ### A. 运行信息

        - 引擎 `ModelEngine` \(ModelEngine.version)；生成命令 `\(command)`
        - 总体种子 \(seeds)，每个种子 \(configuration.usersPerSeed) 人，共 \(results.outcomes.count) 人；\
        每人 \(configuration.dayRange.lowerBound)–\(configuration.dayRange.upperBound) 夜，合计 \(fixed(Double(days) / 365.25, 1)) 人年\
        （确认层激活 \(fixed(Double(null.cusumDays) / 365.25, 1)) 人年）
        - AR(1) 校准 \(configuration.calibrationSimulations) 条模拟路径；场景 \(configuration.scenarios.map(\.title).joined(separator: "、"))\
        \(configuration.population == .phase7 ? "\n- 人群：" + configuration.population.title : "")
        - 率的口径：次数 ÷（该层激活天数 ÷ 365.25），即「每激活人年」。红色事件 = 7 天内的红色并为一次；\
        含误报的周报 = 长期层或行为层至少一条发现落在该周。


        """
    }

    // MARK: - 结论表

    static func verdicts(_ results: ReplayResults) -> String {
        let null = results.nullTally()
        let red = NullTally.rate(null.redEvents, perDays: null.cusumDays)
        let longTerm = NullTally.rate(null.longTermTotal, perDays: null.longTermDays)
        let behavior = NullTally.rate(null.behaviorTotal, perDays: null.behaviorDays)
        let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays)
        let pushes = red.flatMap { r in weeks.map { r + $0 } }
        let infection = results.effectOutcomes.filter { $0.kind == .infection && $0.scenario == .acute }
        let sensitivity = infection.isEmpty ? nil : Double(infection.filter(\.detected).count) / Double(infection.count)
        var rows: [[String]] = []
        func add(_ target: SpecTarget, _ value: Double?, display: String) {
            let verdict = value.map { target.isMet(by: $0) ? "达标" : "**不达标**" } ?? "未评估"
            rows.append([target.metric, target.target, target.source, display, verdict])
        }
        add(.acuteRed, red, display: fixed(red))
        add(.longTerm, longTerm, display: fixed(longTerm))
        add(.behavior, behavior, display: fixed(behavior))
        add(.pushesSuccess, pushes, display: fixed(pushes))
        add(.pushesBudget, pushes, display: fixed(pushes))
        let interval = wilsonInterval(successes: infection.filter(\.detected).count, total: infection.count)
        add(.infectionSensitivity, sensitivity, display: percent(sensitivity) + (interval.map { "（95% 区间 \(percentRange($0))）" } ?? ""))
        let yellow = NullTally.rate(null.yellowClusters, perDays: null.acuteRulesDays)
        rows.append(["急性层黄色簇（R2 候选）/ 激活人年", "规格未给", "规格 7.1「只记录」", fixed(yellow), "—"])
        let kiviniemi = null.swcDays > 0 ? Double(null.kiviniemiDays) / Double(null.swcDays) : nil
        rows.append(["SWC 日级触发（Kiviniemi）占激活日", "规格未给", "规格 5.5；动作 D 的触发之一（8.2）", percent(kiviniemi), "—"])
        return "### B. 结论表（空假设 = 生产口径；感染检出 = 急性注入）\n\n"
            + table(["指标", "规格目标", "出处", "回放结果", "判定"], rows) + "\n"
    }

    // MARK: - 空假设场景

    static func nullScenarios(_ results: ReplayResults) -> String {
        let rows = results.configuration.scenarios.filter(\.isNull).map { scenario -> [String] in
            let t = results.nullTally(scenario)
            return [scenario.title] + nullColumns(t)
        }
        return "### C. 空假设：各层误报率（四种数据口径）\n\n"
            + table(nullHeader(first: "场景"), rows)
            + "\n红色、红色事件、越阈段按确认层激活人年；黄簇按急性规则激活人年；长期、行为按各自激活人年；"
            + "Kiviniemi 为触发日占 SWC 激活日的比例；周报为含误报发现的周数按行为层激活人年。\n\n"
    }

    static func nullHeader(first: String) -> [String] {
        [first, "人数", "确认层人年", "红色", "红色事件", "越阈段", "黄簇", "长期", "长期段", "行为", "行为段", "Kiviniemi", "误报周报"]
    }

    static func nullColumns(_ t: NullTally) -> [String] {
        [
            "\(t.users)",
            fixed(Double(t.cusumDays) / 365.25, 1),
            fixed(NullTally.rate(t.reds, perDays: t.cusumDays)),
            fixed(NullTally.rate(t.redEvents, perDays: t.cusumDays)),
            fixed(NullTally.rate(t.overThresholdEpisodes, perDays: t.cusumDays)),
            fixed(NullTally.rate(t.yellowClusters, perDays: t.acuteRulesDays)),
            fixed(NullTally.rate(t.longTermTotal, perDays: t.longTermDays)),
            fixed(NullTally.rate(t.longTermEpisodes, perDays: t.longTermDays)),
            fixed(NullTally.rate(t.behaviorTotal, perDays: t.behaviorDays)),
            fixed(NullTally.rate(t.behaviorEpisodes, perDays: t.behaviorDays)),
            percent(t.swcDays > 0 ? Double(t.kiviniemiDays) / Double(t.swcDays) : nil),
            fixed(NullTally.rate(t.findingWeeks, perDays: t.behaviorDays)),
        ]
    }

    // MARK: - 亚组

    static func subgroups(_ results: ReplayResults) -> String {
        var rows: [[String]] = []
        let cohortTitles: [UserTraits.Cohort: String] = [
            .male: "男", .femaleTracked: "女·有经期记录", .femaleUntracked: "女·无经期记录",
        ]
        for cohort in UserTraits.Cohort.allCases {
            rows.append([cohortTitles[cohort] ?? cohort.rawValue] + nullColumns(results.nullTally(cohort: cohort)))
        }
        let tiers: [(String, (Double) -> Bool)] = [
            ("不喝酒", { $0 == 0 }),
            ("饮酒 ≤1.5 夜/周", { $0 > 0 && $0 <= 1.5 }),
            ("饮酒 >1.5 夜/周", { $0 > 1.5 }),
        ]
        for (title, predicate) in tiers {
            let tally = results.outcomes.filter { predicate($0.drinkingNightsPerWeek) }
                .compactMap { $0.nullTallies[.null] }.reduce(NullTally(), +)
            rows.append([title] + nullColumns(tally))
        }
        for (index, seed) in results.configuration.populationSeeds.enumerated() {
            rows.append(["种子 \(seed)"] + nullColumns(results.nullTally(seedIndex: index)))
        }
        let perUser = results.perUserRedEventRates().sorted()
        let above3 = perUser.filter { $0 > 3 }.count
        let above6 = perUser.filter { $0 > 6 }.count
        return "### D. 亚组（生产口径空假设）\n\n" + table(nullHeader(first: "亚组"), rows)
            + "\n每人红色事件率的分布（每激活人年）：中位 \(fixed(quantile(perUser, 0.5)))、P75 \(fixed(quantile(perUser, 0.75)))、"
            + "P90 \(fixed(quantile(perUser, 0.9)))、最大 \(fixed(perUser.last))；"
            + ">3 的用户 \(above3)/\(perUser.count)，>6 的用户 \(above6)/\(perUser.count)。\n\n"
    }

    // MARK: - 发现分类

    static func findingBreakdown(_ results: ReplayResults) -> String {
        let null = results.nullTally()
        let names: [FeatureKey: String] = [.vo2Max: "VO2 max", .walkingSpeed: "步速", .sleepRHR: "睡眠 RHR", .lnRMSSD: "ln rMSSD"]
        let longTermRows = LongTermCategory.reportOrder.map { category -> [String] in
            [
                "\(names[category.key] ?? category.key.rawValue) \(category.isImprovement ? "好转" : "恶化")",
                "\(null.longTermFindings[category] ?? 0)",
                fixed(NullTally.rate(null.longTermFindings[category] ?? 0, perDays: null.longTermDays)),
            ]
        }
        let behaviorRows = [(FeatureKey.steps, "步数下降"), (.sleepOnsetShift, "睡眠中点 SD 上升")].map { key, title in
            [
                title,
                "\(null.behaviorFindings[key] ?? 0)",
                fixed(NullTally.rate(null.behaviorFindings[key] ?? 0, perDays: null.behaviorDays)),
            ]
        }
        return "### E. 长期层与行为层的发现分类（生产口径空假设）\n\n"
            + table(["长期层", "次数", "每激活人年"], longTermRows) + "\n"
            + table(["行为层", "次数", "每激活人年"], behaviorRows) + "\n"
    }

    // MARK: - 红色成因与残差诊断

    static func redCauses(_ results: ReplayResults) -> String {
        let reds = AttributionCounts(results.redAttributions)
        let nights = results.nightAttributions
        let items: [(String, KeyPath<AttributionCounts, Int>)] = [
            ("窗内饮酒（当夜或前 3 夜）", \.drinking),
            ("窗内 ≥2 夜饮酒", \.multiNightDrinking),
            ("大强度训练（白天 d−5…d−1，能影响窗内各夜）", \.heavyTraining),
            ("当夜黄体期", \.luteal),
            ("出行跨 ≥2 时区 / 时差反应", \.travel),
            ("窗内热夜", \.hotNight),
            ("窗内假期", \.holiday),
            ("当夜或前夜周末 / 偶发晚睡", \.lateOrWeekend),
            ("当夜带 R0 标签（红色：×1.5 后仍越阈）", \.hasContextLabel),
            ("以上生理扰动都不沾（饮酒、训练、黄体期、时差、热夜）", \.unexplained),
            ("当天的 h 出自 φ 取 0 的校准（残差不足 30）", \.calibratedWithZeroPhi),
        ]
        let rows = items.map { title, item -> [String] in
            let red = reds.share(item)
            let base = nights.share(item)
            let ratio = red.flatMap { r in base.flatMap { $0 > 0 ? r / $0 : nil } }
            return [title, percent(red), percent(base), ratio.map { "×" + fixed($0, 1) } ?? "—"]
        }
        let calibrations = results.calibrations
        let phis = calibrations.map(\.phi).sorted()
        let thresholds = calibrations.map(\.threshold).sorted()
        let zeroPhi = calibrations.filter { $0.phi == 0 }.count
        var out = "### F. 红色成因与确认层残差诊断（生产口径空假设）\n\n"
            + "共 \(reds.total) 次红色、\(nights.total) 个残差夜。成因不互斥；基线 = 同一判据在确认层全部残差夜上的占比，"
            + "倍数 = 占红色 ÷ 基线（≈1 说明这类夜并不比平常更容易红）：\n\n"
            + table(["成因", "占红色", "占全部残差夜", "倍数"], rows)
            + "\n校准 \(calibrations.count) 次：φ 中位 \(fixed(quantile(phis, 0.5)))（四分位 \(fixed(quantile(phis, 0.25)))–\(fixed(quantile(phis, 0.75)))），"
            + "h 中位 \(fixed(quantile(thresholds, 0.5)))（四分位 \(fixed(quantile(thresholds, 0.25)))–\(fixed(quantile(thresholds, 0.75)))）；"
            + "φ 估不出而取 0 的校准 \(zeroPhi) 次。\n\n"
        let scenarios: [ReplayScenario] = [.null, ReplayScenario(effects: .none, data: .noiseOnly)]
        for scenario in scenarios {
            guard let diagnostics = results.diagnostics(scenario) else { continue }
            out += "确认层残差（RHR 基线 z，\(scenario.title)）：干净夜（无 R0 标签、非外源）z 的 SD = \(fixed(diagnostics.cleanSD))（校准假设 1）；"
                + "全部残差夜 z ≥ 2 的占 \(percent(diagnostics.fractionAtLeastTwo))（标准正态 2.3%）；"
                + "基线 MAD ≤ 1 bpm 的夜占 \(percent(diagnostics.fractionMADAtMostOne))。\n\n"
        }
        return out
    }

    // MARK: - 有效应

    static func effects(_ results: ReplayResults) -> String {
        var rows: [[String]] = []
        let groups = Dictionary(grouping: results.effectOutcomes) { EffectGroup(kind: $0.kind, scenario: $0.scenario) }
        for group in groups.keys.sorted() {
            let outcomes = groups[group] ?? []
            rows.append(effectRow(title: group.kind.title, scenario: group.scenario.title, outcomes))
        }
        let infections = results.effectOutcomes.filter { $0.kind == .infection && $0.scenario == .acute }
        let acuteTitle = ReplayScenario.acute.title
        rows.append(effectRow(title: "感染簇·峰值 RHR < 6.5 bpm", scenario: acuteTitle, infections.filter { $0.size < 6.5 }))
        rows.append(effectRow(title: "感染簇·峰值 RHR ≥ 6.5 bpm", scenario: acuteTitle, infections.filter { $0.size >= 6.5 }))
        let cohortTitles: [UserTraits.Cohort: String] = [.male: "男", .femaleTracked: "女·有经期记录", .femaleUntracked: "女·无经期记录"]
        for cohort in UserTraits.Cohort.allCases {
            let title = "感染簇·\(cohortTitles[cohort] ?? cohort.rawValue)"
            rows.append(effectRow(title: title, scenario: acuteTitle, infections.filter { $0.cohort == cohort }))
        }
        return "### G. 有效应：检出率与检出延迟\n\n"
            + table(["效应", "场景", "次数", "检出率", "95% 区间", "同窗背景", "延迟中位（四分位）", "R2 黄", "R3 撤销"], rows)
            + "\n检出判据：感染 / 疫苗 = 确认层红色（窗 = 簇首夜至簇末 + 2 夜 / 首夜起 6 夜）；VO2 = 长期层 VO2 max 恶化发现；"
            + "步数 = 行为层步数发现；作息 = 行为层睡眠中点 SD 发现；睡眠 RHR 缓慢上升 = 长期层睡眠 RHR 恶化发现；"
            + "ln rMSSD 下降 / 回升 = 长期层 ln rMSSD 恶化 / 好转发现（2.11.0 起，裁定 R-F2；第 13 节的「周报候选」口径见 R 表）"
            + "（慢变化的窗 = 开始后 112 夜）。同窗背景 = 成对空跑在同一窗口同一判据命中的比例；"
            + "延迟从效应首夜算，单位夜（0 = 首夜当晚）。95% 区间是 Wilson 区间，把每个效应当独立样本；同一用户的几次效应相关，"
            + "真实区间略宽。\n\n"
    }

    static func effectRow(title: String, scenario: String, _ outcomes: [EffectOutcome]) -> [String] {
        let n = outcomes.count
        func share(_ count: Int) -> String { n > 0 ? percent(Double(count) / Double(n)) : "—" }
        let delays = outcomes.compactMap(\.delay).sorted().map(Double.init)
        let isAcute = outcomes.first.map { $0.kind == .infection || $0.kind == .vaccine } ?? false
        return [
            title, scenario, "\(n)",
            share(outcomes.filter(\.detected).count),
            wilsonInterval(successes: outcomes.filter(\.detected).count, total: n).map(percentRange) ?? "—",
            share(outcomes.filter(\.backgroundHit).count),
            delays.isEmpty ? "—" : "\(fixed(quantile(delays, 0.5), 0))（\(fixed(quantile(delays, 0.25), 0))–\(fixed(quantile(delays, 0.75), 0))）",
            isAcute ? share(outcomes.filter { $0.yellowDelay != nil }.count) : "—",
            outcomes.first?.kind == .vaccine ? share(outcomes.filter(\.revoked).count) : "—",
        ]
    }

    // MARK: - 反事实

    static func acuteVariants(_ results: ReplayResults) -> String {
        let rows = CUSUMVariant.catalog.map { variant -> [String] in
            let tally = results.acuteVariant(variant)
            let infection = tally.detections.filter { $0.key.kind == .infection }.values.reduce(DetectionTally(), +)
            let vaccine = tally.detections.filter { $0.key.kind == .vaccine }.values.reduce(DetectionTally(), +)
            let delays = infection.delays.sorted().map(Double.init)
            return [
                variant.name,
                fixed(NullTally.rate(tally.nullEvents, perDays: tally.nullExposureDays)),
                fixed(NullTally.rate(tally.nullMergedEvents, perDays: tally.nullExposureDays)),
                percent(infection.rate),
                percent(infection.backgroundRate),
                delays.isEmpty ? "—" : fixed(quantile(delays, 0.5), 0),
                percent(vaccine.rate),
            ]
        }
        return "### H. 反事实：确认层（同一轨迹离线重算，「现行」与引擎逐位一致）\n\n"
            + table(["变体", "空假设红色 / 人年", "红色事件 / 人年", "感染检出", "感染同窗背景", "感染延迟中位", "疫苗簇红色"], rows)
            + "\n红色 = 原始次数；红色事件 = 7 天内合并（结论表的口径）。门 = 确认成立时还要当夜或前 2 夜呼吸率或皮温的基线 z 达到该值，"
            + "否则不报、不清零；除标明「热夜皮温也算（2.2.0）」的一行，急性层判为 R4 热夜的那一夜皮温不算（2.3.0）。"
            + "SD 标准化 = 残差除以截至上次校准的干净残差 SD。\n\n"
    }

    static func longTermVariants(_ results: ReplayResults) -> String {
        let magnitudes = ReplayScenario.SlowMagnitude.allCases
        let rows = LongTermVariant.catalog.map { variant -> [String] in
            let tally = results.longTermVariant(variant)
            return [variant.name, fixed(NullTally.rate(tally.nullEvents, perDays: tally.nullExposureDays))]
                + magnitudes.map { percent(tally.detections[EffectGroup(kind: .vo2MaxDecline, scenario: .slow($0))]?.rate) }
        }
        return "### I. 反事实：长期层（在引擎发现上收紧）\n\n"
            + table(["变体", "空假设发现 / 人年"] + magnitudes.map { "VO2 下降检出（\($0.title)）" }, rows) + "\n"
    }

    static func behaviorVariants(_ results: ReplayResults) -> String {
        let magnitudes = ReplayScenario.SlowMagnitude.allCases
        let kinds: [EffectOutcome.Kind] = [.stepsDecline, .sleepIrregularity]
        let rows = BehaviorVariant.catalog.map { variant -> [String] in
            let tally = results.behaviorVariant(variant)
            var row = [variant.name, fixed(NullTally.rate(tally.nullEvents, perDays: tally.nullExposureDays))]
            for kind in kinds {
                for magnitude in magnitudes {
                    row.append(percent(tally.detections[EffectGroup(kind: kind, scenario: .slow(magnitude))]?.rate))
                }
            }
            return row
        }
        var header = ["变体", "空假设发现 / 人年"]
        for kind in kinds {
            for magnitude in magnitudes {
                header.append("\(kind == .stepsDecline ? "步数" : "中点 SD")（\(magnitude.title)）")
            }
        }
        return "### J. 反事实：行为层（按引擎节拍离线重评，「现行」与引擎逐位一致）\n\n" + table(header, rows) + "\n"
    }

    static func bundles(_ results: ReplayResults) -> String {
        let magnitude = ReplayScenario.SlowMagnitude.large
        let rows = ReplayBundle.catalog.map { bundle -> [String] in
            let tally = results.bundle(bundle)
            let infection = tally.detections.filter { $0.key.kind == .infection }.values.reduce(DetectionTally(), +)
            return [
                bundle.name,
                fixed(NullTally.rate(tally.redEvents, perDays: tally.cusumDays)),
                fixed(NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays)),
                fixed(tally.pushesPerYear),
                fixed(tally.pushesUpperBoundPerYear),
                percent(infection.rate),
                percent(tally.detections[EffectGroup(kind: .stepsDecline, scenario: .slow(magnitude))]?.rate),
                percent(tally.detections[EffectGroup(kind: .sleepIrregularity, scenario: .slow(magnitude))]?.rate),
            ]
        }
        return "### K. 候选参数组合：无意义推送合计（长期层保持现行）\n\n"
            + table(
                ["组合", "红色事件 / 人年", "误报周报 / 人年", "无意义推送 / 人年", "推送上界 / 人年", "感染检出", "步数（大幅度）", "中点 SD（大幅度）"],
                rows
            )
            + "\n规格目标：无意义推送 ≤ 6 / 年（规格 2）、≤ 12 / 年（规格 7.4）；感染检出约 70–80%（规格 7.1）。"
            + "无意义推送按红色事件（7 天合并）计；推送上界按原始红色计（规格 7.1 允许同一事件 7 天内再报 1 次升级，"
            + "实际推送介于两者之间）。行为层的「红色后 14 天屏蔽」按该组合自己的红色算。\n\n"
    }

    // MARK: - 冻结上限（R4-5-1）

    static func freezeCapVariants(_ results: ReplayResults) -> String {
        let variants = results.configuration.levelFreezeCaps
        guard !variants.isEmpty else { return "" }
        let riseGroup = EffectGroup(kind: .restingHeartRateRise, scenario: .restingHeartRateRise)
        let rows = variants.map { variant -> [String] in
            let tally = results.freezeCapVariant(variant)
            let null = tally.null
            let infection = tally.detections[EffectGroup(kind: .infection, scenario: .acute)] ?? DetectionTally()
            let rise = tally.detections[riseGroup] ?? DetectionTally()
            let red = NullTally.rate(null.redEvents, perDays: null.cusumDays)
            let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays)
            let worse = null.longTermFindings[LongTermCategory(key: .sleepRHR, isImprovement: false)] ?? 0
            let better = null.longTermFindings[LongTermCategory(key: .sleepRHR, isImprovement: true)] ?? 0
            return [
                variant.name,
                fixed(red),
                percent(infection.rate) + (wilsonInterval(successes: infection.detected, total: infection.total)
                    .map { "（\(percentRange($0))）" } ?? ""),
                fixed(NullTally.rate(null.longTermTotal, perDays: null.longTermDays)),
                fixed(NullTally.rate(worse, perDays: null.longTermDays)) + " / " + fixed(NullTally.rate(better, perDays: null.longTermDays)),
                fixed(red.flatMap { r in weeks.map { r + $0 } }),
                percent(null.cusumDays > 0 ? Double(tally.frozenDays) / Double(null.cusumDays) : nil),
                percent(rise.rate) + (wilsonInterval(successes: rise.detected, total: rise.total).map { "（\(percentRange($0))）" } ?? ""),
                percent(rise.backgroundRate),
                delayCell(rise.delays),
                "+\(tally.riseGainedVersusUnbounded) / −\(tally.riseLostVersusUnbounded)",
                "\(tally.nullNonFiniteUsers) / \(tally.riseNonFiniteUsers)",
            ]
        }
        let streaks = variants.first.map { results.freezeCapVariant($0).streakLengths.sorted().map(Double.init) } ?? []
        let totalDays = streaks.reduce(0, +)
        let beyond = variants.compactMap(\.capDays).map { cap -> String in
            let longer = streaks.filter { $0 > Double(cap) }.count
            let released = streaks.reduce(0) { $0 + max(0, $1 - Double(cap)) }
            return "> \(cap) 天 \(percent(streaks.isEmpty ? nil : Double(longer) / Double(streaks.count)))"
                + "（段内第 \(cap) 天之后的天数占 \(percent(totalDays > 0 ? released / totalDays : nil))）"
        }
        return "### L. 反事实：确认层冻结上限（引擎按各 L 整段重跑）\n\n"
            + table(
                [
                    "变体", "红色事件 / 人年", "感染检出（95% 区间）", "长期层发现 / 人年", "其中 RHR 恶化 / 好转", "无意义推送 / 人年",
                    "RHR 水平冻结天数占确认层激活日", "缓慢 RHR 上升检出（95% 区间）", "同窗背景", "延迟中位（四分位）",
                    "对 ∞ 成对：多检出 / 少检出", "睡眠 RHR DLM 出现非有限（空跑 / 上升场景人数）",
                ],
                rows
            )
            + "\nL = 本段统计量连续 > 0 的第 1…L 天冻结五个 WHOOP 生理特征的 DLM 水平，第 L + 1 天起恢复更新（统计量、越阈、确认、门不变）；"
            + "∞ = 2.6.0 的规则。每个 L 让引擎在空跑、急性注入、缓慢 RHR 上升三个场景上整段重跑（同一人群、同一噪声、同一种子），"
            + "不是离线重算。缓慢 RHR 上升 = +0.1 bpm/日爬坡 8 周后保持，检出 = 长期层睡眠 RHR 恶化发现，窗 = 开始后 112 夜，"
            + "延迟从上升首夜算；同窗背景 = 同一 L 的空跑同窗命中。无意义推送与结论表同一口径（红色事件 + 含误报的周报）。"
            + "对 ∞ 成对 = 同一次上升注入、这个 L 检出而 ∞ 没检出的次数 / 反过来的次数（McNemar 的两个不一致格）。"
            + "非有限 = 睡眠 RHR 的 DLM 某天一步算出非有限值被拒（R-2-2），多半从此停摆；只含数值完好用户的对照见 N 表。\n\n"
            + "空跑里统计量连续 > 0 的段（与 L 无关）：共 \(streaks.count) 段、\(fixed(totalDays, 0)) 天；长度中位 \(fixed(quantile(streaks, 0.5), 0))、"
            + "P90 \(fixed(quantile(streaks, 0.9), 0))、P99 \(fixed(quantile(streaks, 0.99), 0))、最长 \(fixed(streaks.last, 0)) 天；"
            + beyond.joined(separator: "、") + "。\n\n"
    }

    static func freezeCapProtection(_ results: ReplayResults) -> String {
        let variants = results.configuration.levelFreezeCaps
        guard !variants.isEmpty else { return "" }
        let worse = LongTermCategory(key: .sleepRHR, isImprovement: false)
        let rows = variants.map { variant -> [String] in
            let tally = results.freezeCapVariant(variant)
            let peaks = tally.infectionLevelPeaks.sorted()
            let residuals = tally.infectionLevelResiduals.sorted()
            return [
                variant.name,
                percent(tally.infectionNights > 0 ? Double(tally.infectionPositiveNights) / Double(tally.infectionNights) : nil),
                percent(tally.infectionPositiveNights > 0
                    ? Double(tally.infectionReleasedNights) / Double(tally.infectionPositiveNights) : nil),
                "\(fixed(quantile(peaks, 0.5))) / \(fixed(quantile(peaks, 0.9))) / \(fixed(peaks.last))",
                "\(fixed(quantile(residuals, 0.5))) / \(fixed(quantile(residuals, 0.9)))",
                fixed(NullTally.rate(tally.acute.longTermFindings[worse] ?? 0, perDays: tally.acute.longTermDays)),
                fixed(NullTally.rate(tally.null.longTermFindings[worse] ?? 0, perDays: tally.null.longTermDays)),
            ]
        }
        return "### M. 冻结上限：急性期的基线保护（急性注入对成对空跑，同一 L）\n\n"
            + table(
                [
                    "变体", "感染夜统计量 > 0", "其中因上限解冻", "感染簇 RHR 水平抬高峰值 中位 / P90 / 最大（bpm）",
                    "簇末后第 2 周残留 中位 / P90（bpm）", "急性注入：长期层 RHR 恶化 / 人年", "空跑：长期层 RHR 恶化 / 人年",
                ],
                rows
            )
            + "\n感染夜 = 感染簇首夜至簇末、确认层激活的夜；「因上限解冻」= 统计量 > 0 但本段已超过 L 天、水平照常更新的夜。"
            + "水平抬高 = 同一 L 下急性注入跑的睡眠 RHR DLM 水平减成对空跑（按生活计划夜配对），峰值取簇首夜至簇末 + 14 夜，"
            + "残留取簇末 + 8…+ 14 夜的平均——冻结要防的正是急性期读数进基线；只收空跑与急性注入在所有 L 下睡眠 RHR 都数值完好的用户"
            + "（\(variants.first.map { results.freezeCapVariant($0).infectionLevelPeaks.count } ?? 0) 个感染簇）。\n\n"
    }

    static func freezeCapIntact(_ results: ReplayResults) -> String {
        let variants = results.configuration.levelFreezeCaps
        guard !variants.isEmpty else { return "" }
        let worse = LongTermCategory(key: .sleepRHR, isImprovement: false)
        let better = LongTermCategory(key: .sleepRHR, isImprovement: true)
        let rows = variants.map { variant -> [String] in
            let tally = results.freezeCapVariant(variant)
            let null = tally.nullIntact
            let rise = tally.intactRiseDetections
            let red = NullTally.rate(null.redEvents, perDays: null.cusumDays)
            let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays)
            return [
                variant.name,
                "\(null.users)",
                fixed(NullTally.rate(null.longTermFindings[worse] ?? 0, perDays: null.longTermDays)) + " / "
                    + fixed(NullTally.rate(null.longTermFindings[better] ?? 0, perDays: null.longTermDays)),
                fixed(red.flatMap { r in weeks.map { r + $0 } }),
                "\(rise.total)",
                percent(rise.rate) + (wilsonInterval(successes: rise.detected, total: rise.total).map { "（\(percentRange($0))）" } ?? ""),
                percent(rise.backgroundRate),
                delayCell(rise.delays),
            ]
        }
        return "### N. 冻结上限：睡眠 RHR 数值完好的用户（各 L 同一批）\n\n"
            + table(
                [
                    "变体", "空跑用户", "空跑：长期层 RHR 恶化 / 好转 / 人年", "空跑：无意义推送 / 人年", "缓慢上升次数",
                    "缓慢 RHR 上升检出（95% 区间）", "同窗背景", "延迟中位（四分位）",
                ],
                rows
            )
            + "\n数值完好 = 在所有评估的 L 下该场景的睡眠 RHR DLM 每天都有输出（空跑按空跑判、缓慢上升按缓慢上升跑判），"
            + "所以各行是同一批用户、成对可比。\n\n"
    }

    // MARK: - DLM 数值完好（R4-5-2）

    /// 各场景（生产引擎）里 DLM 至少一天没有输出的用户数——第 11.3 节「数值失效」的判定口径。有回归块的两个键单列（`.regressionOnly`
    /// 部分更新只在它们身上做事），其余九个键合一列（任一键失效即计）。
    static func featureOutages(_ results: ReplayResults) -> String {
        let covariateKeys: [FeatureKey] = [.sleepRHR, .lnRMSSD]
        let others = FeatureKey.allCases.filter { !covariateKeys.contains($0) }
        let rows = results.configuration.scenarios.map { scenario -> [String] in
            let outage = results.featureOutage(scenario)
            let otherUsers = results.outcomes.filter { outcome in
                others.contains { (outcome.featureOutages[scenario]?.failedUsers($0) ?? 0) > 0 }
            }.count
            return [scenario.title, "\(results.outcomes.filter { $0.featureOutages[scenario] != nil }.count)"]
                + covariateKeys.flatMap { key in
                    ["\(outage.failedUsers(key))", percent(outage.outageFraction(key))]
                }
                + ["\(otherUsers)"]
        }
        return "### O. DLM 数值完好：各场景至少一天没有输出的用户数（生产引擎）\n\n"
            + table(
                [
                    "场景", "人数", "睡眠 RHR：失效用户", "睡眠 RHR：缺席天数占比", "ln rMSSD：失效用户", "ln rMSSD：缺席天数占比",
                    "其余九个特征：失效用户",
                ],
                rows
            )
            + "\n失效 = 该特征的 DLM 至少一天没有输出（R-2-2 拒掉一步：滤波结果或更新后状态含非有限值、水平方差为负，状态回退到步前）——"
            + "第 11.3 节的判定口径（L 表最后一列、N 表的「数值完好」同一判据）。缺席天数占比 = 没有输出的天数 ÷ 引擎推进的天数。"
            + "有回归块的只有睡眠 RHR 与 ln rMSSD，TRAINING 夜与确认层冻结期对它们做 `.regressionOnly` 部分更新（R4-5-2 修的正是这条路）。\n\n"
    }

    /// P 表（实地核对 1，R-F1）：空假设各口径下一眼坡度的档位分布、Care 连续段、Care 直接跳 Go 的次数，与动作 D 的两个 HRV 来源的频率。
    static func slopeTiers(_ results: ReplayResults) -> String {
        let scenarios = results.configuration.scenarios.filter(\.isNull)
        let rows = scenarios.map { scenario -> [String] in
            let tally = results.slopeTiers(scenario)
            let runs = tally.longestCareRuns.sorted().map(Double.init)
            let perYear = { (count: Int) in NullTally.rate(count, perDays: tally.swcDays) }
            return [
                scenario.title,
                percent(tally.share(.go)), percent(tally.share(.steady)), percent(tally.share(.care)), percent(tally.share(.recover)),
                percent(tally.swcDays > 0 ? Double(tally.missingTierDays) / Double(tally.swcDays) : nil),
                "\(fixed(quantile(runs, 0.5), 0)) / \(fixed(quantile(runs, 0.9), 0)) / \(fixed(runs.last, 0))",
                fixed(perYear(tally.careRunsAtLeastWeek), 1),
                fixed(perYear(tally.careToGo), 1),
                fixed(perYear(tally.hrvBelowBandDays), 1), fixed(perYear(tally.hrvDailyDropDays), 1), fixed(perYear(tally.hrvEitherDays), 1),
            ]
        }
        return "### P. 一眼坡度的档位与动作 D 的 HRV 来源（空假设；实地核对 1，裁定 R-F1）\n\n"
            + table(
                [
                    "场景", "Go 平地", "Steady 缓坡", "Care 上坡", "Recover 陡坡", "缺档", "每人最长 Care 段：中位 / P90 / 最长（天）",
                    "≥ 7 天的 Care 段 / 激活人年", "Care 直接跳 Go / 激活人年", "D·带下 天 / 激活人年", "D·单夜骤降 天 / 激活人年",
                    "D·两者任一 天 / 激活人年",
                ],
                rows
            )
            + "\n只数 SWC 带层激活的天（首个打分日 + 28 天起）。档位与结算同一条链（`StatusItem.tier`）：急性黄或确认红 → Recover，其余按 7 日均值"
            + "相对带的位置（带下 Care、带内 Steady、带上 Go）；TRAVEL、未打分、7 日均值不可评估的日子缺档（画面取缓坡虚线）。"
            + "Care 段 = 相邻 SWC 激活日连续为 Care；Care 直接跳 Go = 前一个激活日是 Care、当天是 Go（带中心跳变的台阶）。"
            + "动作 D 的来源与 `TriggerEvaluator` 同一判据：带下 = 带位置 below；单夜骤降 = Kiviniemi 日级触发且当夜 d_t(ln rMSSD) ≤ −0.23（R-A5）；"
            + "第三个来源（前两天 strain ≥ 个人 P90）与带无关，不在表里。D 真正出现还要过急性限制与冷却（规格 8.3），这里是来源成立的天数。\n\n"
    }

    /// Q 表（实地核对 1 的追加验证 (b)；2.11.0 起三个 ln rMSSD 场景）：注入的爬坡与保持两段里，带这一路还剩多少 Care。
    static func hrvBand(_ results: ReplayResults) -> String {
        let changes = results.hrvChanges
        guard !changes.isEmpty else { return "" }
        var rows: [[String]] = []
        for kind in [EffectOutcome.Kind.hrvDecline, .hrvFastDecline, .hrvRise] {
            let group = changes.filter { $0.kind == kind }
            guard !group.isEmpty else { continue }
            let ramp = group.map(\.ramp).reduce(HRVChangeOutcome.Share(), +)
            let hold = group.map(\.hold).reduce(HRVChangeOutcome.Share(), +)
            let nullRamp = group.map(\.nullRamp).reduce(HRVChangeOutcome.Share(), +)
            let nullHold = group.map(\.nullHold).reduce(HRVChangeOutcome.Share(), +)
            rows.append([kind.title, "爬坡 8 周（开始后第 0–55 夜）", percent(ramp.fraction), percent(nullRamp.fraction), "\(ramp.swcDays)"])
            rows.append([kind.title, "保持 8 周（第 56–111 夜）", percent(hold.fraction), percent(nullHold.fraction), "\(hold.swcDays)"])
        }
        return "### Q. ln rMSSD 慢变化：一眼坡度还看得见多少（R-F1 的 28 日滚动带）\n\n"
            + table(["效应", "窗口", "注入跑：Care 占 SWC 激活日", "成对空跑：Care 占比", "SWC 激活日数"], rows)
            + "\n只数 SWC 带层激活的天；档位口径同 P 表。回升注入的 Care 比空跑少是预期的（7 日均值在带的上方）。\n\n"
    }

    /// R 表（裁定 R-F2）：长期层 ln rMSSD 对三个注入场景的检出、反方向发现、周报候选口径，以及各空假设口径下的 ln rMSSD 误报率。
    static func hrvLongTermDetection(_ results: ReplayResults) -> String {
        var rows: [[String]] = []
        for kind in [EffectOutcome.Kind.hrvDecline, .hrvFastDecline, .hrvRise] {
            let outcomes = results.effectOutcomes.filter { $0.kind == kind }
            guard !outcomes.isEmpty else { continue }
            let changes = results.hrvChanges.filter { $0.kind == kind }
            let n = outcomes.count
            let detected = outcomes.filter(\.detected).count
            let interval = wilsonInterval(successes: detected, total: n)
            let share = { (count: Int) in percent(n > 0 ? Double(count) / Double(n) : nil) }
            rows.append([
                kind.title, "\(n)", share(detected), interval.map(percentRange) ?? "—", share(outcomes.filter(\.backgroundHit).count),
                delayCell(outcomes.compactMap(\.delay)), share(changes.filter(\.oppositeDirectionHit).count),
                "\(share(changes.filter(\.digestCandidateHit).count)) / \(share(changes.filter(\.digestCandidateBackground).count))",
            ])
        }
        var nullRows: [[String]] = []
        for scenario in results.configuration.scenarios.filter(\.isNull) {
            let tally = results.nullTally(scenario)
            let worse = tally.longTermFindings[LongTermCategory(key: .lnRMSSD, isImprovement: false)] ?? 0
            let better = tally.longTermFindings[LongTermCategory(key: .lnRMSSD, isImprovement: true)] ?? 0
            nullRows.append([
                scenario.title, "\(worse)", "\(better)",
                fixed(NullTally.rate(worse, perDays: tally.longTermDays)), fixed(NullTally.rate(better, perDays: tally.longTermDays)),
                fixed(NullTally.rate(worse + better, perDays: tally.longTermDays)),
                fixed(NullTally.rate(tally.longTermTotal - worse - better, perDays: tally.longTermDays)),
            ])
        }
        return "### R. 长期层 ln rMSSD（裁定 R-F2）：检出、延迟与误报\n\n"
            + (rows.isEmpty ? "" : table(
                ["效应", "次数", "检出（同方向 ln rMSSD 发现）", "95% 区间", "同窗背景", "延迟中位（四分位）", "窗内反方向发现", "周报候选口径：注入 / 背景"],
                rows
            ) + "\n")
            + table(
                ["空假设口径", "ln rMSSD 恶化（次）", "好转（次）", "恶化 / 激活人年", "好转 / 激活人年", "合计 / 激活人年", "其余三个特征 / 激活人年"],
                nullRows
            )
            + "\n检出窗 = 效应开始后 112 夜（爬坡 8 周 + 保持 8 周），延迟从效应首夜算；同窗背景 = 成对空跑同窗同判据命中。"
            + "反方向 = 窗内长期层报了 ln rMSSD 的相反方向（下降报好转、回升报恶化）。周报候选口径 = 第 13 节 Q 表的判据"
            + "（下降：窗内任何一条长期层恶化或行为层发现；回升：任何一条长期层好转），不区分特征，与 2.10.0 的 37 / 120 = 背景 37 / 120 对照。"
            + "误报率按长期层激活人年（第 27 周起）；「其余三个特征」= VO2 max、步速、睡眠 RHR，应与 2.10.0 逐项相同。\n\n"
    }

    /// S 表（裁定 R-F2）：急性注入会不会让 ln rMSSD 长期层多报，多报的是否集中在确认层红色之后 14 天内（行为层屏蔽窗）。
    static func hrvAcuteInteraction(_ results: ReplayResults) -> String {
        let tally = results.hrvLongTerm
        guard tally.acute.longTermDays > 0 else { return "" }
        let rows = [("空跑（生产口径）", tally.null), ("急性注入", tally.acute)].map { title, counts -> [String] in
            [
                title, fixed(Double(counts.longTermDays) / 365.25, 1),
                fixed(NullTally.rate(counts.worsening, perDays: counts.longTermDays)),
                fixed(NullTally.rate(counts.improving, perDays: counts.longTermDays)),
                "\(counts.worseningAfterRed) / \(counts.worsening)", "\(counts.improvingAfterRed) / \(counts.improving)",
            ]
        }
        return "### S. 长期层 ln rMSSD 与急性层：感染簇会不会被读成 8 周变化\n\n"
            + table(
                ["场景", "长期层激活人年", "ln rMSSD 恶化 / 人年", "好转 / 人年", "恶化里红色后 14 天内（次 / 总）", "好转里红色后 14 天内（次 / 总）"],
                rows
            )
            + "\n急性注入与空跑是同一人群、同一噪声，差别只来自约每 90 夜一次的感染或疫苗簇（感染簇 ln rMSSD 峰值 −0.15…−0.40）。"
            + "「红色后 14 天内」= 发现当天或之前 14 天内同一次回放有确认层红色（行为层的屏蔽窗，规格 7.3）。\n\n"
    }

    /// T 表（裁定 R-F2）：长期层 ln rMSSD 的反事实——更高的 MCID、行为层同款的红色后屏蔽。
    static func hrvVariants(_ results: ReplayResults) -> String {
        let kinds: [(EffectOutcome.Kind, ReplayScenario)] = [
            (.hrvDecline, .hrvDecline), (.hrvFastDecline, .hrvFastDecline), (.hrvRise, .hrvRise),
        ]
        let present = kinds.filter { results.configuration.scenarios.contains($0.1) }
        let rows = HRVLongTermVariant.catalog.map { variant -> [String] in
            let tally = results.hrvVariant(variant)
            return [
                variant.name,
                fixed(NullTally.rate(tally.nullEvents, perDays: tally.nullExposureDays)),
                fixed(NullTally.rate(tally.acuteEvents, perDays: tally.acuteExposureDays)),
            ] + present.map { kind, scenario in
                let detection = tally.detections[EffectGroup(kind: kind, scenario: scenario)]
                return "\(percent(detection?.rate))，\(delayCell(detection?.delays ?? []))"
            }
        }
        return "### T. 反事实：长期层 ln rMSSD（在引擎发现上收紧）\n\n"
            + table(
                ["变体", "空跑 ln rMSSD 发现 / 人年", "急性注入 ln rMSSD 发现 / 人年"]
                    + present.map { "\($0.0.title)：检出，延迟中位（四分位）" },
                rows
            )
            + "\n只能收紧：比 0.087 低的 MCID 不起作用（n_week ≤ 7 时 MDC95_week = 0.23 / √n_week ≥ 0.087），更宽的门离线得不到。"
            + "红色后屏蔽 = 发现当天或之前 14 天内有确认层红色则不报。延迟单位夜，从效应首夜算。\n\n"
    }

    /// U 表（裁定 R-F3）：两种慢波动空跑的波动本身——幅度、时间尺度，以及波动自己在 8 周里走过 MCID / −0.12 那么远的夜占比。
    static func hrvWander(_ results: ReplayResults) -> String {
        let rows = HRVWander.Shape.allCases.compactMap { shape -> [String]? in
            let tally = results.hrvWander(shape)
            guard tally.users > 0 else { return nil }
            let amplitudes = tally.amplitudes.sorted()
            let timescales = tally.timescales.sorted()
            let timescaleCell: String
            switch shape {
            case .weeklyAR1:
                timescaleCell = "φ_w 中位 \(fixed(quantile(timescales, 0.5)))（\(fixed(timescales.first))–\(fixed(timescales.last))）"
            case .sinusoid:
                timescaleCell = "周期中位 \(fixed(quantile(timescales, 0.5), 0)) 天（\(fixed(timescales.first, 0))–\(fixed(timescales.last, 0))）"
            }
            let share = { (count: Int) in percent(tally.nights > 0 ? Double(count) / Double(tally.nights) : nil) }
            return [
                ReplayScenario(effects: .none, data: shape.dataVariant).title, "\(tally.users)",
                "\(fixed(quantile(amplitudes, 0.5), 3))（\(fixed(amplitudes.first, 3))–\(fixed(amplitudes.last, 3))）", timescaleCell,
                fixed(tally.eightWeekChangeSD, 3), share(tally.nightsAboveMCID), share(tally.nightsAboveTarget),
            ]
        }
        guard !rows.isEmpty else { return "" }
        return "### U. ln rMSSD 慢波动空跑（裁定 R-F3）：波动本身有多大\n\n"
            + table(
                [
                    "空假设口径", "人数", "幅度 ln：中位（范围）", "时间尺度", "8 周前后差的 SD（ln）", "8 周前后差的绝对值 > 0.075（MCID）的夜",
                    "绝对值 > 0.12 的夜",
                ],
                rows
            )
            + "\n幅度：月尺度慢波动 = 周节点 AR(1) 的平稳 SD，正弦 = 振幅；8 周前后差 = 波动值 w(d) − w(d − 56)，按回放的全部夜（d ≥ 56）统计，"
            + "只量波动本身（不含夜间噪声与其余生理成分）。两种口径都是空假设：波动均值回归，没有持续的变化。\n\n"
    }

    /// V 表（裁定 R-F3）：长期层 ln rMSSD 四个旋钮的网格。每个折扣让引擎整段重跑，另三个旋钮在同一轨迹上离线重评（与引擎第 8 步同一段代码）。
    static func hrvTuningGrid(_ results: ReplayResults) -> String {
        let grid = results.configuration.hrvTuningGrid
        guard !grid.isEmpty else { return "" }
        var compared = 0
        var mismatches = 0
        let rows = grid.map { settings -> [String] in
            let tally = results.hrvTuning(settings)
            compared += tally.engineComparedDays
            mismatches += tally.engineMismatches
            let standard = tally.nullRate(.production)
            let wander = tally.nullRate(.hrvWander)
            let longTerm = tally.longTermTotalRate
            let pushes = tally.falsePushRate
            var violations: [String] = []
            if let standard, standard > HRVTuningConstraints.standardNullMaximum { violations.append("标准空跑") }
            if let wander, wander > HRVTuningConstraints.wanderNullMaximum { violations.append("慢波动") }
            if let longTerm, longTerm > HRVTuningConstraints.longTermTotalMaximum { violations.append("长期层合计") }
            if let pushes, pushes > HRVTuningConstraints.falsePushMaximum { violations.append("推送") }
            let dedup = { (variant: ReplayScenario.DataVariant) in tally.deduplicatedNullRate(variant) }
            return [
                settingsName(settings),
                fixed(standard), fixed(wander), fixed(tally.nullRate(.hrvWanderSinusoid)), fixed(tally.nullRate(.noiseOnly)),
                "\(fixed(dedup(.production))) / \(fixed(dedup(.hrvWander)))",
                fixed(longTerm), fixed(pushes),
                detectionCell(tally.detections[.hrvDecline], withInterval: true),
                detectionCell(tally.detections[.hrvFastDecline], withInterval: false),
                detectionCell(tally.detections[.hrvRise], withInterval: false),
                violations.isEmpty ? "✓" : "✗ " + violations.joined(separator: "、"),
            ]
        }
        return "### V. 长期层 ln rMSSD 的网格（裁定 R-F3）：趋势折扣 × 可信水平 × 节拍 × 幅度门\n\n"
            + table(
                [
                    "设定（折扣 · 可信水平 · 节拍 · 幅度门）", "ln rMSSD 误报 / 激活人年：生产口径", "月尺度慢波动", "正弦慢波动", "只有噪声",
                    "周报去重后：生产口径 / 月尺度慢波动", "长期层合计 / 激活人年", "无意义推送 / 人年", "−0.12 下降：检出（95% 区间）· 背景 · 延迟中位",
                    "−0.24 下降：检出 · 背景 · 延迟中位", "+0.12 回升：检出 · 背景 · 延迟中位", "约束",
                ],
                rows
            )
            + "\n主网格 = 折扣 {0.96, 0.97, 0.98, 0.985, 0.99} × 可信水平 {90%, 85%, 80%} × 节拍 {28, 14, 7} 天 × 幅度门两种；加密 = 折扣 0.975 "
            + "× 三个可信水平 × 节拍 {28, 14} × 两种门，与可信水平 87.5% × 折扣 {0.97, 0.98} × 节拍 {28, 14} × 两种门。"
            + "约束（任务书）：ln rMSSD 误报生产口径 ≤ \(fixed(HRVTuningConstraints.standardNullMaximum))、月尺度慢波动 ≤ "
            + "\(fixed(HRVTuningConstraints.wanderNullMaximum)) / 激活人年，长期层合计 ≤ \(fixed(HRVTuningConstraints.longTermTotalMaximum, 0)) / 激活人年，"
            + "无意义推送 ≤ \(fixed(HRVTuningConstraints.falsePushMaximum, 1)) / 人年；正弦慢波动与只有噪声只作对照。"
            + "误报按发现条数计（节拍越密，同一段起伏报的条数越多）；「周报去重后」= 同方向的上一条计入的在 56 天内则不计（规格 7.4 周报去重同一窗）。"
            + "长期层合计 = 另三个特征（与设定无关）+ 该设定的 ln rMSSD；无意义推送 = 红色事件（与设定无关）+ 含误报的周（ln rMSSD 换成该设定的发现）。"
            + "检出 = 窗内（开始后 112 夜）同方向 ln rMSSD 发现，背景 = 同折扣、同设定的生产口径空跑同窗命中，延迟单位夜、从效应首夜算。"
            + "2.11.0 = 裁定 R-F2 的设定；生产 = 本次运行的引擎（\(ModelEngine.version)）的设定。"
            + "每个折扣的引擎设定（该折扣 + 生产的另三个旋钮）上逐日比对离线重评与引擎自己报的 ln rMSSD 长期发现：比了 \(compared) 天，"
            + "不一致 \(mismatches) 天。\n\n"
    }

    /// W / X 表（裁定 R-F3）：满足约束的设定里 −0.12 缓慢下降检出最高的几个，与 2.11.0 成对比较（同一批注入逐个比）。只排序、不裁定。
    /// W 按任务书的口径（误报按发现条数）；X 是敏感性读法（两条 ln rMSSD 误报按周报去重口径）。
    static func hrvTuningFrontier(_ results: ReplayResults, deduplicated: Bool, count: Int = 8) -> String {
        let grid = results.configuration.hrvTuningGrid
        guard grid.contains(.rulingF2) else { return "" }
        let reference = results.hrvTuning(.rulingF2)
        guard let referenceDecline = reference.detections[.hrvDecline], referenceDecline.total > 0 else { return "" }
        let feasible = grid.map { ($0, results.hrvTuning($0)) }.filter {
            HRVTuningConstraints.isSatisfied(by: $0.1, deduplicated: deduplicated)
        }
        let ranked = feasible.sorted { lhs, rhs in
            let a = lhs.1.detections[.hrvDecline]?.detected ?? 0
            let b = rhs.1.detections[.hrvDecline]?.detected ?? 0
            return a != b ? a > b : lhs.0 < rhs.0
        }
        let rows = ranked.prefix(count).map { settings, tally -> [String] in
            let decline = tally.detections[.hrvDecline] ?? DetectionTally()
            let points = { (a: Double?, b: Double?) -> String in
                guard let a, let b else { return "—" }
                let value = (a - b) * 100
                return (value >= 0 ? "+" : "−") + fixed(abs(value), 0)
            }
            let discordance = tally.discordance(versus: reference, kind: .hrvDecline).map { "+\($0.gained) / −\($0.lost)" } ?? "—"
            let net = decline.rate.flatMap { r in decline.backgroundRate.map { r - $0 } }
            let referenceNet = referenceDecline.rate.flatMap { r in referenceDecline.backgroundRate.map { r - $0 } }
            let rate = { (variant: ReplayScenario.DataVariant) in
                "\(fixed(tally.nullRate(variant))) / \(fixed(tally.deduplicatedNullRate(variant)))"
            }
            return [
                settingsName(settings), percent(decline.rate), points(decline.rate, referenceDecline.rate), percent(decline.backgroundRate),
                points(net, referenceNet), discordance, rate(.production), rate(.hrvWander),
                fixed(tally.longTermTotalRate), fixed(tally.falsePushRate),
            ]
        }
        let title = deduplicated
            ? "### X. 敏感性：两条 ln rMSSD 误报按周报去重口径算约束时，−0.12 检出最高的设定\n\n"
            : "### W. 约束内 −0.12 缓慢下降检出最高的设定（与 2.11.0 成对比较）\n\n"
        let reading = deduplicated
            ? "两条 ln rMSSD 误报约束按周报去重口径（同方向 56 天内的第二条不计）、长期层合计与推送两条不变时"
            : "满足 V 表四条约束（误报按发现条数）"
        return title
            + table(
                [
                    "设定", "−0.12 检出", "对 2.11.0（百分点）", "同窗背景", "检出 − 背景 对 2.11.0（百分点）", "成对：多检出 / 少检出",
                    "生产口径误报：条数 / 去重", "月尺度慢波动误报：条数 / 去重", "长期层合计", "无意义推送",
                ],
                rows
            )
            + "\n\(reading)的 \(feasible.count) 个设定按 −0.12 检出数降序（并列按设定顺序）取前 \(count) 个。成对 = 同一用户同一次 −0.12 注入，"
            + "本设定检出而 2.11.0 没检出 / 反过来的次数（McNemar 的两个不一致格，共 \(referenceDecline.total) 次注入）。"
            + "检出 − 背景：检出率减去同窗背景率（背景 = 同设定的空跑同窗命中，设定越松背景越高）。\n\n"
    }

    /// 网格设定的名字：「δ 0.97 · 90% · 28 天 · MDC 与 MCID」，2.11.0 与生产设定加标注。
    static func settingsName(_ settings: LongTermTrendSettings) -> String {
        let gate: String
        switch settings.magnitudeGate {
        case .mdcAndMCID: gate = "MDC 与 MCID"
        case .mcidOnly: gate = "只 MCID"
        }
        let level = settings.credibleLevel * 100
        let levelText = fixed(level, level.rounded() == level ? 0 : 1) + "%"
        var name = "δ \(fixed(settings.trendDiscount, 3)) · \(levelText) · \(settings.evaluationIntervalDays) 天 · \(gate)"
        var tags: [String] = []
        if settings == .rulingF2 { tags.append("2.11.0") }
        if settings == .production { tags.append("**生产**") }
        if !tags.isEmpty { name += "（" + tags.joined(separator: "、") + "）" }
        return name
    }

    /// 检出 · 背景 · 延迟中位；`withInterval` 时检出后附 95% Wilson 区间。
    static func detectionCell(_ tally: DetectionTally?, withInterval: Bool) -> String {
        guard let tally, tally.total > 0 else { return "—" }
        let interval = withInterval
            ? wilsonInterval(successes: tally.detected, total: tally.total).map { "（" + percentRange($0) + "）" } ?? ""
            : ""
        let delays = tally.delays.sorted().map(Double.init)
        let median = delays.isEmpty ? "—" : fixed(quantile(delays, 0.5), 0)
        return "\(percent(tally.rate))\(interval) · \(percent(tally.backgroundRate)) · \(median)"
    }

    /// 延迟中位（四分位），单位夜；没有检出为「—」。
    static func delayCell(_ delays: [Int]) -> String {
        let sorted = delays.sorted().map(Double.init)
        guard !sorted.isEmpty else { return "—" }
        return "\(fixed(quantile(sorted, 0.5), 0))（\(fixed(quantile(sorted, 0.25), 0))–\(fixed(quantile(sorted, 0.75), 0))）"
    }

    // MARK: - 排版

    static func table(_ header: [String], _ rows: [[String]]) -> String {
        var out = "| " + header.joined(separator: " | ") + " |\n"
        out += "|" + header.map { _ in "---" }.joined(separator: "|") + "|\n"
        for row in rows {
            out += "| " + row.joined(separator: " | ") + " |\n"
        }
        return out
    }

    /// 固定小数位，POSIX 区域、不分组（报告逐字节可重现，不随系统语言变）。
    static func fixed(_ value: Double?, _ digits: Int = 2) -> String {
        guard let value, value.isFinite else { return "—" }
        return value.formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(digits)).grouping(.never)
        )
    }

    static func percent(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return fixed(value * 100, 0) + "%"
    }

    /// 比例的 95% Wilson 区间（Wilson 1927）；n = 0 为 nil。
    static func wilsonInterval(successes: Int, total n: Int) -> ClosedRange<Double>? {
        guard n > 0 else { return nil }
        let z = 1.959_964
        let p = Double(successes) / Double(n)
        let nd = Double(n)
        let denominator = 1 + z * z / nd
        let center = (p + z * z / (2 * nd)) / denominator
        let halfWidth = z * (p * (1 - p) / nd + z * z / (4 * nd * nd)).squareRoot() / denominator
        return max(0, center - halfWidth)...min(1, center + halfWidth)
    }

    static func percentRange(_ range: ClosedRange<Double>) -> String {
        fixed(range.lowerBound * 100, 0) + "–" + percent(range.upperBound)
    }

    /// 线性插值分位数（R type 7）；空数组 nil。
    static func quantile(_ sorted: [Double], _ p: Double) -> Double? {
        guard !sorted.isEmpty else { return nil }
        let position = p * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        let weight = position - Double(lower)
        return sorted[lower] * (1 - weight) + sorted[upper] * weight
    }
}
