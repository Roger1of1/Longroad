import Foundation

/// 动作引擎包的命名空间、版本与动作库标签（规格第 8 节；阶段 4b 计划 Task 13–16）。
///
/// 结构（阶段 4b 计划 Task 13）：
/// - **动作库**（`ActionLibrary`）：规格 8.2 的六条动作（A 走 N 分钟、B X 点前躺下、C 多睡 M 分钟、D 别上强度、E 空动作、
///   W 本周补一次户外有氧），每条 ≥ 2 种措辞（占位，UI 定稿时再定）。
/// - **触发源判定**（`TriggerEvaluator`）：给定截至今天的逐日输入（`ActionDay`），确定性地给出今天成立的触发源、每个源的
///   偏离量（`TriggerQuantities`，审计用）、不可评估的源与急性是否激活。选择在 `ActionSelector`。
/// - **参数**（`ActionParameterCalculator`）：A 的 N、B 的 X、C 的 M（规格 8.2 参数列）。
/// - **冷启动开放**（`ActionColdStart`）：规格 8.4、14。
/// - **选择**（Task 14，`ActionSelector`）：急性只留 D / E、优先级 D > A > B > C、连续 2 天与 14 天 5 次冷却（只数已投放）、
///   措辞轮换、E 巩固句；每个周期恰好一条 `DailyActionDecision`，`replay` 与逐日生产路径逐位相同。
/// - **字幕行**（`ActionSubtitle`、`ActionCopy`、`WalkProgress`）：早窗 / 晚窗 / 次日 04:00，A 的走动段进度只读会话。
/// - **周动作**（`WeeklyActionSelector`）：W 的两个来源、急性、周冷却与措辞轮换。
/// - **采纳判定**（Task 15，`AdoptionJudge`）：规格 8.2 的被动采纳信号，窗口关闭后事后判定，输入缺失判「不可判」。
/// - **派生触发校准**（Task 15，`TriggerCalibrator`）：触发 2、3 的阈值在首 60 天上回放、按「≤ 1 次 / 30 天」一次性校准。
///
/// 依赖边界：Foundation、VitalsCore、ModelEngine、AgeEngine、FocusSession（Task 14 的走动进度只读会话段）；不 import SwiftData / HealthKit / os。
/// 包内禁止 `Date()`、`Calendar.current`、`TimeZone.current`、系统随机数、`Hasher`、`Task`（阶段 4b 计划 Global Constraints「确定性」）。
/// 所有窗口按 `dayIndex` 取，不按条数取；历史数组进函数后先按 `dayIndex` 排序、同 `dayIndex` 取最后一个（`DaySeries`）。
public enum ActionEngine {
    /// 包版本（阶段 4b 计划「命名与版本」表），写进每条决定。1.1.0（阶段 5 copy-en，裁定 R-P5-A4）：决定与时窗不再存文字
    ///（语言中立的一行 + 显示时按语言渲染），detail 少了 `"text"` 键；选择、轮换、时窗逐位不变。
    /// 1.2.0（阶段 7 Task 27，裁定 R-P7-36，审计第 15 项、缺陷 14）：A 的采纳对照个人近 28 天同时段的步数基线（不再以前一日为对照——
    /// 触发日本来就低，「回到平常」被当成采纳）；C 改为「今晚提前 M 分钟上床」（钟点 = 60 日环形中位入睡 − M，采纳看次夜入睡），
    /// 动作库换成 `actions-v2`。选择、冷却、轮换、时窗与 1.1.0 相同（C 的参数多了钟点）。
    public static let version = "1.2.0"
    /// 动作库标签：换动作集合、候选条件或参数公式必须换标签（措辞轮换不算）。`actions-v2`（1.2.0）：C 的措辞与采纳判据换了。
    public static let libraryTag = "actions-v2"
    /// 还能按（动作、措辞序号、参数、语言）重新渲染的库标签：当前的与 `actions-v1`（1.1.0 起决定不存文字，旧库的模板留在
    /// `ActionConstants.Copy` 里按标签取）。别的标签显示存的旧文字（`DailyActionDecision.legacyText`）。
    public static let renderableLibraryTags: Set<String> = [libraryTag, legacyLibraryTagV1]
    /// 1.0.0 / 1.1.0 的动作库标签。
    public static let legacyLibraryTagV1 = "actions-v1"
}
