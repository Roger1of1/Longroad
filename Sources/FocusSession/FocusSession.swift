import Foundation

/// 专注会话包的命名空间与版本（规格 10.5：读书专注「岩台加走动」、运动专注计时壳、成本四量、自评、Live Activity 内容模型）。
///
/// 依赖边界：只 import Foundation、VitalsCore；纯值语义，不依赖 ActivityKit / SceneEngine（姿态用 rawValue 字符串传）。
/// 时刻全部由调用方 / 事件携带，包内不读时钟。
/// 版本：3.0.0 起；3.1.0（阶段 3 第二波优化）：`LiveActivityContent.upcomingWeather` 改为 `[UpcomingWeather]`（ActivityKit 内容状态的
/// Codable 形状变了，app 与 widget 同源编译一起换）；`.start` 不再覆盖已过兜底但未 `end` 的会话。
public enum FocusSession {
    public static let version = "3.1.0"
}
