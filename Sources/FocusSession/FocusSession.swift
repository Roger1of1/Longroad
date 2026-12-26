import Foundation

/// 专注会话包的命名空间与版本（规格 10.5：读书专注「岩台加走动」、运动专注计时壳、成本四量、自评、Live Activity 内容模型）。
///
/// 依赖边界：只 import Foundation、VitalsCore；纯值语义，不依赖 ActivityKit / SceneEngine（姿态用 rawValue 字符串传）。
/// 时刻全部由调用方 / 事件携带，包内不读时钟。
/// 版本：3.0.0 起；3.1.0（阶段 3 第二波优化）：`LiveActivityContent.upcomingWeather` 改为 `[UpcomingWeather]`（ActivityKit 内容状态的
/// Codable 形状变了，app 与 widget 同源编译一起换）；`.start` 不再覆盖已过兜底但未 `end` 的会话。
/// 3.2.0（阶段 4 Task 8，规格 9.2 每对节奏）：`FocusEvent.start` 收每对节奏 `rhythms` 与实验标签 `experimentTag`（替换单一 `rhythm`），
/// `FocusSessionState.pairRhythms` 由段表反推；只给一个节奏、标签 nil 时与 3.1.0 逐位相同。`isEligibleReadingSegment` 改为整场口径
///（裁定 R4-7-1：兜底收尾那场的读段全部不合格）。
/// 3.3.0 (25 December 2026, D-UI-28): a session ends with one plain sentence, how long it was ("You focused for 1h 35m"), instead of clauses about
/// the heart rate ("Sat 95 min, HR a bit high, fast drop after walks"). The four measures of `FocusCost` and every encoding are unchanged.
public enum FocusSession {
    public static let version = "3.3.0"
}
