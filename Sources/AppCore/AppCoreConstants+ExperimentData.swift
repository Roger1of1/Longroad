import Foundation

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
        /// 找「今晨引擎输出」时回看的 `engineRun` 事件记录时刻深度（急性候选与当日标签用它）。
        /// 裁定值，规格未给：结算每天一次、重放也写同一周期的事件，两天足够取到最新结算周期的最新一条；取不到按没有输出（非急性、无标签）。（2026-09-24）
        public static let engineOutputLookback: TimeInterval = 2 * 86_400

        // MARK: - 规格 9.2–9.4：周分析与生命周期（阶段 4 Task 10）

        /// 生命周期状态（`ExperimentLifecycleState`，`ExperimentCodec` 编码）在 App Group defaults 里的键（阶段 4 计划「SharedDefaults 新键」）。
        public static let lifecycleDefaultsKey = "experiment.lifecycle"
        /// 每周一次的分析结果事件（detail = `ExperimentAnalysis`，`ExperimentCodec` 编码；阶段 4 计划「新事件种类」）。
        public static let analysisEventKind = "experimentAnalysis"
        /// 生命周期模式变化时的事件（detail = 变化后的 `ExperimentLifecycleState`，`ExperimentCodec` 编码）。
        public static let lifecycleEventKind = "experimentLifecycle"
        /// 周分析读引擎输出与周期记录时，从最早单元的 `plannedStart` 再往前回看多久（按事件记录时刻与周期起点）。
        /// 单元的周期 = 会话开始时最新结算的周期，它的 `engineRun` 在那次结算时写（记录时刻 ≥ 周期起点，早于会话）。
        /// 裁定值，规格未给：14 天覆盖「两周没结算却照常读书」；更旧的结算周期取不到输出时按无标签、非急性处理（与 `ExperimentUnitService`
        /// 取不到今晨输出时同一口径）。（2026-09-24）
        public static let analysisContextLookback: TimeInterval = 14 * 86_400
        /// journal 标签对齐到库里周期的容差（规格 11.7「按 cycle 起止时间与 API 的 cycle.id 对齐」；阶段 4 收口）：标签的 `cycleStart`
        /// 取起点最近的周期，两者相差不超过它才算同一个周期。
        /// 裁定值，规格未给：导出 CSV 的时刻到秒、API 到毫秒，同一周期正常只差不到 1 秒；留到 1 小时是给「导出之后 WHOOP 又改了
        /// 入睡时刻、库里是改前的周期」这类事后编辑。周期之间相隔一整夜到一天，1 小时内不会有第二个周期，取最近者不会配错；
        /// 对不上的标签（库里没有那个周期）丢掉，不猜。（2026-09-24）
        public static let journalCycleMatchTolerance: TimeInterval = 3_600
    }
}
