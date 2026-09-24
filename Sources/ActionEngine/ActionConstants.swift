import Foundation

/// 动作引擎的全部规格常量（规格第 8 节及其引用的 5.2、5.4、6.5、6.6、14、15；核对日期 2026-09-24）。
///
/// 规则（阶段 4b 计划 Global Constraints「常量集中」）：
/// - 分子枚举，一个子枚举一个文件：`Triggers`（触发源判定）、`Parameters`（N / X / M）、`ColdStart`（冷启动开放）、
///   `Priority`（D > A > B > C）、`Cooldown`（反习惯化与措辞轮换）、`Subtitle`（字幕时窗）、`Weekly`（W 的周冷却）、`Copy`（文案）、
///   `Adoption`（采纳判据与窗口，Task 15）、`Calibration`（派生触发校准，Task 15）。
/// - 每条带规格章节号；规格没给数值的写 `// 裁定值，规格未给：<理由>（裁定 R-A<n>）`，并列入计划文末「需要真实数据校准的参数清单」。
/// - 与别的包同义的常量**引用**原常量（本包看得见 VitalsCore、ModelEngine、AgeEngine）；引用不到的（Ingestion、SceneEngine、
///   AppCore 里的）在 Task 16 的 `AppCoreTests` 里写相等测试钉住。
/// - 窗口一律以 `dayIndex` 计（「天」即引擎行下标之差），不按条数。
public enum ActionConstants {

    /// 一天的分钟数：当地钟点分钟的模（X、入睡时刻、睡眠中点）。单位换算，非裁定。
    public static let minutesPerDay: Int = 1_440

    /// 一分钟的秒数。单位换算，非裁定。
    public static let secondsPerMinute: Double = 60

    /// 日决定的回看天数 L：今天 t 的决定只读 dayIndex ∈ [t − L, t − 1] 的历史（`ActionDay`）与投放记录（`IssuedAction`）。
    /// = 选择要读的各窗里伸得最远的那个：入睡中位 [t − 60, t − 1]（`Triggers.onsetMedianWindowDays`）与措辞轮换
    /// [t − 60, t − 1]（`Cooldown.variantLookbackDays`）；其余（P90、微生命中位、X 的 60 日窗 [t − 59, t]，触发 2 的断链 14 天，
    /// 冷却 [t − 13, t − 1] 等）都在里面（测试逐项钉住）。逐日生产路径（Task 16）至少给这么长，结果与从头回放逐位相同。
    public static let decisionLookbackDays: Int = 60
}
