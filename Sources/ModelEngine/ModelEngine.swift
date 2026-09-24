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
    /// rows 算，不进快照），长期层 70 天内不评估睡眠 RHR（设备阶跃被趋势斜率吸收，否则会报成 8 周累计变化；2.6.0 撤掉）。快照新增可选字段 `hardwareChangeDays`（老 JSON 解出 nil），供 `EngineService` 发现换设备日期变了而全量重放。
    /// 有更换行的序列数值结果有变，故升 minor、全量重放一次。没有更换行时与 2.4.0 逐位相同：`EngineVersionFingerprintTests` 三个常量
    /// 未动，快照的 `hardwareChangeDays` 恒为 nil（`HardwareChangeEngineTests`）。
    ///
    /// 2.6.0（阶段 4 Task 5，2026-09-24）两件事：
    /// 1. δ_level 第 12 周重选（规格 5.1 / 14）。八个首块为 `.level` 的键（`EngineParameters.FeatureModel.reselectedFeatureKeys`；趋势块
    ///    不重选）从第 0 天起各带三个影子滤波器（δ ∈ {0.95, 0.96, 0.98}），与主滤波器（0.97）同输入步进，累计燃烧期（前 14 个贡献步）后的
    ///    一步预测对数似然 ℓ。首个打分日 + 84 天那天（第 6 步之后）逐键判定：燃烧期后 ≥ 42 步、且 argmax 领先 0.97 ≥ 1 nat（对数贝叶斯
    ///    因子）才换，换即把选中的影子状态整体换入——该键此后与「从第 0 天起就用选定 δ」逐位相同。只选一次；冷启动重置回收集期。
    ///    快照新增 `discountSelection`（2.5.0 的 JSON 缺键解出收集期初值），输出新增 `discountReselection`（只在选定日非 nil，
    ///    `EngineService` 另落 `discountReselection` 事件）。选定日之前与 2.5.0 逐位相同（`EngineVersionFingerprintTests` 的前 84 行指纹）；
    ///    选定后换了 δ 的键数值有变。
    /// 2. 控制者裁定 R4-4-1（修订阶段 2 的 R-3-1）：硬件更换期的过程噪声倍数 ×10 只加在先验的**水平那一格**（R₀₀ += 9·W_level，
    ///    W_level = R₀₀ − P₀₀），不再以等效折扣作用于整个首块——规格 5.7 原文是「水平项」。睡眠 RHR 的趋势斜率因此不再吸收设备阶跃，
    ///    Task 4 的「更换后 70 天不评估睡眠 RHR 长期层」撤掉。合成验证：+8 / +12 / −8 bpm 阶跃在更换后 0–120 天里没有一天构成长期层发现
    ///   （逐日探针，夹具噪声与真实量级噪声都是）；−12 bpm 在真实量级噪声下 |Δ̂| 峰值 2.1（MCID 2.0），第 23–30 天里最多 5 天成立，
    ///    评估日恰好落在这几天会报一次；偏差 ≥ 14 bpm（夹具噪声）在第 38–70 天前后成立。真实的 8 周持续变化照常检出。
    ///    k = 1 不进这段，平日路径与 2.5.0 逐位相同；首块只有水平的键 R₀₀ 与等效折扣数学上相同，只差水平与其它块的跨项。
    ///
    /// 2.7.0（2026-09-24，控制者裁定 R4-5-1，依据 `docs/replay-results.md` 第 11 节回放）：确认层冻结上限。规格 7.1「CUSUM 统计量 > 0
    /// 期间冻结 DLM 水平更新」加上限 L = 28 天（`EngineParameters.CUSUM.levelFreezeCapDays`）：本段统计量连续 > 0 的第 1…28 天冻结，
    /// 第 29 天起五个 WHOOP 生理特征的水平恢复更新，直到统计量回到 0 或被清零、下一段重新计（按日历天，缺失夜照计）；统计量照常累积，
    /// 越阈、确认、门与报红都不变。起因：2.2.0 的门让「连续两夜越阈、呼吸率与皮温不升」不报红也不清零，缓慢持续的 RHR 上升让统计量
    /// 长期 > 0，水平被永久冻住，长期层学不到（急性病簇平均约 6 天，冻结数周到数月没有依据）。快照的 `CUSUMState` 新增可选字段
    /// `positiveStreakDays`（本段天数；nil ⇔ 统计量为 0；2.6.0 的 JSON 缺键解出 nil）。回放（约 300 人年，L ∈ {10, 14, 21, 28, ∞}
    /// 各让引擎整段重跑）：红色事件 3.00 / 人年、感染检出 67% 各 L 逐夜相同（确认层不读 DLM）；+0.1 bpm/日 × 8 周的缓慢 RHR 上升，
    /// 长期层检出 ∞ 的 74% → 82%（与 ∞ 成对多检出 10 次、少检出 0 次；睡眠 RHR 数值完好的用户上 82% → 89%），延迟中位 73 → 65 夜；
    /// 空跑里统计量 > 0 的段只有 2% 长过 28 天、感染夜只有 1% 因上限解冻，感染簇的水平抬高与 ∞ 无差别；长期层 0.67 → 0.61 / 人年、
    /// 无意义推送 5.62 → 5.57。L 取候选里满足「缓慢上升被学到」的最小改动。回放同时发现睡眠 RHR 的 DLM 在约 30% 的合成用户上某天起
    /// 非有限、此后停摆（`.regressionOnly` 部分更新不保正定，TRAINING 夜与冻结都走它；与上限无关、2.6.0 就有），见报告第 11.3 节，待另行裁定。
    /// 没有长过 28 天的段的序列与 2.6.0 逐位相同（`EngineVersionFingerprintTests` 三个常量未动）；传 `levelFreezeCapDays: nil`
    /// 与 2.6.0 逐位相同（`LevelFreezeCapTests` 钉住 2.6.0 源码在缓慢上升夹具上的指纹）。数值结果对长段有变，故升 minor、全量重放一次。
    public static let version = "2.7.0"
}
