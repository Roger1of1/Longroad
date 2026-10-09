import Foundation
import Ingestion

extension AppCoreConstants {

    // MARK: - 规格 9.2 / 18：实验数据通路（阶段 4 Task 8）

    /// 实验单元的入库与迟到补填（`ExperimentUnitService`）。统计常量（p、分钟、覆盖门、采纳门）在 `Experiment.ExperimentConstants`，
    /// 这里只放 app 进程的调度量。命名避开模块名 `Experiment`。
    public enum ExperimentData {
        /// 迟到补填窗：会话结束后 48 小时内，心率覆盖 < 60%（或 HR_base 当时不可得）的单元在每次结算成功后重拉心率桶；
        /// 窗口到期以当时值定稿、不再动。规格 18「手表心率同步延迟」实测项。
        /// 裁定值，规格未给：Apple Watch 与 iPhone 不在一起时心率可延迟到下次靠近才同步，常见数小时、偶有过夜；48 h 覆盖两个结算日。
        /// 真实数据校准见阶段 4 计划「需要真实数据校准的参数清单」第 9 条（结束时与 +2 h / +24 h / +48 h 的覆盖分布）。（2026-09-24）
        public static let lateFillWindow: TimeInterval = 48 * 3_600
        /// 迟到补填回看多少天的单元（按 `plannedStart`）：窗口已过、却因为 app 没被打开而没定稿的单元，在这个范围内会被补一次定稿。
        /// 裁定值，规格未给：7 天覆盖「出差一周没开 app」；更早的未定稿单元保持未定稿，分析按覆盖门本身取舍，不依赖定稿标记。（2026-09-24）
        public static let lateFillLookbackDays = 7

        // MARK: - 规格 9.2–9.4：周分析与生命周期（阶段 4 Task 10）

        /// 生命周期状态（`ExperimentLifecycleState`，`ExperimentCodec` 编码）在 App Group defaults 里的键（阶段 4 计划「SharedDefaults 新键」）。
        public static let lifecycleDefaultsKey = "experiment.lifecycle"
        /// 每周一次的分析结果事件（detail = `ExperimentAnalysis`，`ExperimentCodec` 编码；阶段 4 计划「新事件种类」）。
        public static let analysisEventKind = "experimentAnalysis"
        /// 生命周期模式变化时的事件（detail = 变化后的 `ExperimentLifecycleState`，`ExperimentCodec` 编码）。
        public static let lifecycleEventKind = "experimentLifecycle"
        /// 单元所属的引擎行（会话开始所在的真实周期或占位行，`ExperimentAnalysisInputsBuilder.owningRow`；阶段 4 收口 M1、R4-C-3）
        /// 由开始 ≤ 会话开始的最后一个真实周期锚定，这个周期的起点最多早于会话开始多久——计划与周分析同一条规则；周分析因此从最早单元的
        /// `plannedStart` 往前回看这么久读周期记录与引擎输出（`engineRun` 的记录时刻 ≥ 它的行开始）。锚定周期更早的不算（周期表缺了
        /// 一大段）：计划时按没有周期（非急性、无标签），分析时退回单元计划时记下的周期。
        /// 裁定值，规格未给：只是防御上限——WHOOP 周期正常一天一个，锚定周期的起点离会话超过 14 天只可能是周期表缺了一大段。（2026-09-24）
        public static let analysisContextLookback: TimeInterval = 14 * 86_400
        /// journal 标签对齐到库里周期的容差（规格 11.7「按 cycle 起止时间与 API 的 cycle.id 对齐」；阶段 4 收口）：标签的 `cycleStart`
        /// 取起点最近的周期，两者相差不超过它才算同一个周期。
        /// 裁定值，规格未给：导出 CSV 的时刻到秒、API 到毫秒，同一周期正常只差不到 1 秒；留到 1 小时是给「导出之后 WHOOP 又改了
        /// 入睡时刻、库里是改前的周期」这类事后编辑。周期之间相隔一整夜到一天，1 小时内不会有第二个周期，取最近者不会配错；
        /// 对不上的标签（库里没有那个周期）丢掉，不猜。（2026-09-24）
        public static let journalCycleMatchTolerance: TimeInterval = JournalAlignment.cycleMatchTolerance

        // MARK: - 阶段 7 Task 8：走动段开始的提示（裁定 R-P7-9）

        /// 一场会话的提示决定（detail = 读段序号升序的 `[PromptDecision]`，`ExperimentCodec` 编码；阶段 7 计划「新事件种类」）。
        /// 会话开始、单元入库后落一条，同一会话只落一次；挂在会话所属的周期上。
        public static let segmentPromptEventKind = "segmentPrompt"
    }
}
