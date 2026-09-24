import Foundation

/// 计算引擎的命名空间与版本。
///
/// 规格 11.1：engineState 带语义化 `engineVersion`。计划「命名与版本」表：任何改变状态布局或
/// 数值结果的改动都升 minor；Task 17 的 `EngineService` 发现版本变化即全量重放。
public enum ModelEngine {
    /// 2.1.0（阶段 3 Task 2）：校准夜不进检测器；女性黄体期分层基线、皮温 z 分母下限、LUTEAL 入 R0；
    /// 快照新增可选字段 `anchor`（老 JSON 解出 nil）。数值结果对含校准夜或女性档案的序列有变，故升 minor、全量重放一次。
    ///
    /// 2.2.0（2026-09-24，控制者按 `docs/replay-results.md` 的回放结论裁定采纳推荐组合）：
    /// - 确认层次要通道门：连续两夜越阈时，还要当夜或前 2 夜呼吸率或皮温的基线 z ≥ 2 才报红；门不开不报、不清零，
    ///   输出新增 `cusumGateWithheld`、两个通道都无 z 时记 `cusum.secondaryGateUnassessable`。快照新增可选字段
    ///   `lastSecondaryElevatedDay` / `lastSecondaryAssessedDay`（老 JSON 解出 nil）。
    /// - 行为层回归去掉月份哑变量，只留截距与周序斜率（`WeeklyMean.month` 与 R-13-1 的自由度门槛一并删除）。
    /// 红色变少改变 `lastRedDay`（行为层屏蔽）与「统计量 > 0 冻结 DLM 水平」的时长，行为层发现的斜率与判定也变，数值结果有变，
    /// 故升 minor、全量重放一次。门只在「确认成立」的夜起作用、行为层只在评估周起作用：没有被门挡下的确认、也没有行为层发现的序列
    /// 逐位不变（`EngineVersionFingerprintTests` 三个常量未动）。
    ///
    /// 2.3.0（2026-09-24，控制者按 `docs/replay-results.md` 第 9.4 节核验的回放裁定采纳「R4 热夜的皮温不计入门」）：
    /// 急性层当夜判为 R4 热夜（`AcuteVerdict.hotNight`，判据只在 `AcuteRuleEngine`：皮温_z ≥ 2 且 RHR↑ / HRV↓ 且 RR_z < 1）时，
    /// 该夜的皮温 z 不算次要通道门的证据；呼吸率照常计入。理由：与规格 7.1 R4「不视为发热」和 R2 的次要通道（热夜不进 R2）一致；
    /// 回放预测（第 9.4 节，在 2.2.0 的轨迹上离线算）：红色事件 3.39 → 3.00 / 人年、感染检出 67% 不变、无意义推送 5.93 → 5.57、
    /// 上界 6.24 → 5.76。生产引擎复核（第 10 节）：急性层与预测逐夜相同；推送 5.62、上界 5.80——多出的 0.05 来自长期层（见下文冻结时长）。
    /// 门的记忆改在第 4 步（急性规则）之后记，快照布局不变（`lastSecondaryElevatedDay` 只改「什么算证据」，热夜当夜定稿、不需分通道）。
    /// 挡下的确认不清零会延长「统计量 > 0 冻结 DLM 水平」，数值结果有变，故升 minor、全量重放一次。门只在「确认成立」的夜起作用，
    /// 且只对 R4 热夜的皮温：没有热夜的序列逐位不变（`EngineVersionFingerprintTests` 三个常量未动）。
    ///
    /// 2.4.0（阶段 4 Task 3，2026-09-24）：公共假日。规格 5.2 WEEKEND「周五、周六夜及公共假日」与规格 5.1 工作日二值项同源于
    /// 按居住地的静态休息日表（VitalsCore `HolidayCalendar`，CN / GB / JP / US，CN 含调休上班日）：WEEKEND(夜 D) ⇔ D + 1 是休息日，
    /// 工作日二值项(行 t) = D 是工作日 ? 1 : 0，D = `FeatureRow.nightAnchorDate`。行新增可选字段 `isWorkday`（Ingestion 填；
    /// nil = 旧规则），快照布局不变。假日前后的 WEEKEND 与行为特征的二值项变了，R0 调阈与行为 DLM 的数值结果有变，故升 minor、
    /// 全量重放一次。无假日表（WORLD / `.weekdayOnly`、或年份不在表内）时 WEEKEND 与二值项与 2.3.0 逐日相同：`isWorkday == nil`
    /// 的行与按 `.weekdayOnly` 填了 `isWorkday` 的行整段重放逐位相同（`HolidayEngineEquivalenceTests`），
    /// `EngineVersionFingerprintTests` 三个常量未动。
    ///
    /// 2.5.0（阶段 4 Task 4，2026-09-24）：WHOOP 硬件更换的触发。规格 5.7 的状态机（阶段 2 R-6-2 的 `hardwareChangeDaysRemaining`）
    /// 接上触发：行新增 `hardwareChanged`（Ingestion 按设置里登记的更换日期标「日期之后的第一行」；缺省 false，旧 JSON 缺键解出 false）。
    /// 更换行当天第 0 步：五个 WHOOP 生理特征（`hardwareChangeFeatureKeys`）水平过程噪声 ×10 持续 14 天，急性检测器与 SWC 带重置，
    /// 记 `engine.hardwareChange`；此后滞后基线（含皮温 60 日趋势）与 SWC 带只取更换行及之后的夜（`HardwareChangeFloor`，每天从
    /// rows 算，不进快照），长期层 70 天内不评估睡眠 RHR（设备阶跃被趋势斜率吸收，否则会报成 8 周累计变化）。快照新增可选字段 `hardwareChangeDays`（老 JSON 解出 nil），供 `EngineService` 发现换设备日期变了而全量重放。
    /// 有更换行的序列数值结果有变，故升 minor、全量重放一次。没有更换行时与 2.4.0 逐位相同：`EngineVersionFingerprintTests` 三个常量
    /// 未动，快照的 `hardwareChangeDays` 恒为 nil（`HardwareChangeEngineTests`）。
    public static let version = "2.5.0"
}
