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
    }
}
