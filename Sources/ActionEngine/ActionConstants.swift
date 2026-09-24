import Foundation

/// 动作引擎的全部规格常量（规格第 8 节及其引用的 5.2、5.4、6.5、6.6、14、15；核对日期 2026-09-24）。
///
/// 规则（阶段 4b 计划 Global Constraints「常量集中」）：
/// - 分子枚举，一个子枚举一个文件：`Triggers`（触发源判定）、`Parameters`（N / X / M）、`ColdStart`（冷启动开放）；
///   Task 14、15 另加 `Priority`、`Cooldown`、`Subtitle`、`Weekly`、`Copy`、`Adoption`、`Calibration`。
/// - 每条带规格章节号；规格没给数值的写 `// 裁定值，规格未给：<理由>（裁定 R-A<n>）`，并列入计划文末「需要真实数据校准的参数清单」。
/// - 与别的包同义的常量**引用**原常量（本包看得见 VitalsCore、ModelEngine、AgeEngine）；引用不到的（Ingestion、SceneEngine、
///   AppCore 里的）在 Task 16 的 `AppCoreTests` 里写相等测试钉住。
/// - 窗口一律以 `dayIndex` 计（「天」即引擎行下标之差），不按条数。
public enum ActionConstants {

    /// 一天的分钟数：当地钟点分钟的模（X、入睡时刻、睡眠中点）。单位换算，非裁定。
    public static let minutesPerDay: Int = 1_440

    /// 一分钟的秒数。单位换算，非裁定。
    public static let secondsPerMinute: Double = 60
}
