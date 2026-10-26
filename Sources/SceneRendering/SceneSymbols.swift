import SceneEngine

/// 场景里长期保留的 SF Symbols（不随占位渲染器删除）：天气符号用于锁屏 accessoryCircular / accessoryInline 与占位背景
///（规格 10.6 家族表「天气符号」；Live Activity 改用笔记本的天气记号，D-UI-9）。名字都在 iOS 26 SF Symbols 里（测试逐个核对）。
/// 自评的五个小人不再是 SF Symbols：结束弹层、分段自评、打卡与 Live Activity 一律用 `RatingFigureStrip`（A3，例外 E9）。
public enum SceneSymbols {

    /// 晴 = 太阳；多云 = 云遮住太阳的一半（规格 10.1「一朵云从右侧进入并遮住太阳的一半」）；雨 = 云 + 雨丝。
    public static func weather(_ weather: Weather) -> String {
        switch weather {
        case .clear: "sun.max.fill"
        case .cloudy: "cloud.sun.fill"
        case .rain: "cloud.rain.fill"
        }
    }
}
