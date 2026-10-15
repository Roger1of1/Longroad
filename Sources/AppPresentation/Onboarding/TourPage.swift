import Foundation
import SceneEngine

/// 价值说明的三页（阶段 6 第 3.2 节第 1 步、裁定 R-P6-21）：坡度 = 今天的阻力；天气 = 接下来几个小时；在首页点「Start focus」开始专注、
/// 到点起身走走（A1：只有首页的按钮开始专注，画上不再能点；第三页另说走动节奏会变、可在设置里关）。每页一张**示例**场景：本类型只给示例的语义参数（坡度档、天气、姿态、位置），
/// 视图用 `SceneSamples.parameters(...)` 拼成 `SceneParameters` 交给 `SceneView`（`SceneRendering` 不在本包的依赖里）。
/// 页面的字是视图里的 `onboarding.tour.*` 键（无数字，第 4 节第 6 条）。Field Notebook 的引导沿用这三组示例（D-UI-10 第 17 条：陡坡、下雨、读书），
/// 画上的铅笔旁注与坡度四档的铅笔圈跟着示例走（「steep today」、圈在 Steep 上）。
public enum TourPage: Int, Sendable, CaseIterable {
    case slope
    case weather
    case focus

    /// 下一页；最后一页之后为 nil（引导进入夜间数据一步）。
    public var next: TourPage? {
        TourPage(rawValue: rawValue + 1)
    }

    /// 上一页；第一页之前为 nil。
    public var previous: TourPage? {
        TourPage(rawValue: rawValue - 1)
    }

    /// 示例的坡度：坡度一页画陡坡（讲阻力），其余两页画缓坡，不抢各自的主题。
    public var sampleSlope: SlopeTier {
        switch self {
        case .slope: .steep
        case .weather, .focus: .gentle
        }
    }

    /// 示例的天气：天气一页画雨（低谷里，去走走），其余两页晴。
    public var sampleWeather: Weather {
        switch self {
        case .weather: .rain
        case .slope, .focus: .clear
        }
    }

    /// 示例的姿态：专注一页画坐着读书，其余两页走路。
    public var samplePosture: Posture {
        switch self {
        case .focus: .reading
        case .slope, .weather: .walking
        }
    }

    /// 示例里小人在路上的位置 u ∈ [0, 1]（只为三张画看起来不一样）。
    public var samplePosition: Double {
        switch self {
        case .slope: 0.3
        case .weather: 0.5
        case .focus: 0.6
        }
    }
}
