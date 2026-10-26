import Foundation
import SceneEngine

/// 价值说明讲的三件事（阶段 6 第 3.2 节第 1 步、裁定 R-P6-21）：坡度 = 今天的阻力；天气 = 接下来几个小时；在首页点「Start focus」开始专注、
/// 到点起身走走（A1：只有首页的按钮开始专注，画上不再能点；另说走动节奏会变、可在设置里关）。
///
/// One page since 23 October 2026 (Roger: onboarding cut to 5–6 pages; the three "the picture" pages became one): one **example**
/// picture and the three things as rows under it, in this order. The name stays `TourPage` (each case was a page until then; the
/// rows keep the identifiers `onboarding.tourPage.<case>`). 本类型只给示例的语义参数（坡度档、天气、姿态、位置），视图用
/// `SceneSamples.parameters(...)` 拼成 `SceneParameters` 交给 `SceneView`（`SceneRendering` 不在本包的依赖里）。页面的字是视图里的
/// `onboarding.tour.*` 键（无数字，第 4 节第 6 条）。
public enum TourPage: Int, Sendable, CaseIterable {
    case slope
    case weather
    case focus

    /// 示例的坡度：陡坡（讲阻力；坡度那一排的铅笔圈与旁注「Steep today」跟着它）。
    public static let exampleSlope: SlopeTier = .steep

    /// 示例的天气：晴（天空那一排不圈，旁注「Next few hours」指着天）。
    public static let exampleWeather: Weather = .clear

    /// 示例的姿态：走路。
    public static let examplePosture: Posture = .walking

    /// 示例里小人在路上的位置 u ∈ [0, 1]。
    public static let examplePosition: Double = 0.3
}
