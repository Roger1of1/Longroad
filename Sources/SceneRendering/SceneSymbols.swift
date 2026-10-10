import SceneEngine

/// 场景里长期保留的 SF Symbols（不随占位渲染器删除）：天气符号用于锁屏 accessoryCircular / accessoryInline 与占位背景
///（规格 10.6 家族表「天气符号」；Live Activity 改用笔记本的天气记号，D-UI-9）；自评的五个小人（规格 10.5「自评」）现在只给
/// app 内的结束弹层与打卡（`RatingFaces`、`CheckInSheet`；Live Activity 改用 `RatingFigureStrip`），第 3 步换掉它们之后删（例外 E9）。
/// 名字都在 iOS 26 SF Symbols 里（测试逐个核对）。
public enum SceneSymbols {

    /// 晴 = 太阳；多云 = 云遮住太阳的一半（规格 10.1「一朵云从右侧进入并遮住太阳的一半」）；雨 = 云 + 雨丝。
    public static func weather(_ weather: Weather) -> String {
        switch weather {
        case .clear: "sun.max.fill"
        case .cloudy: "cloud.sun.fill"
        case .rain: "cloud.rain.fill"
        }
    }

    /// 自评一到五的小人（规格 10.5「五个小人表情从拖着腿到精神抖擞」）：弯腰歇着 → 站着 → 走 → 跑 → 张开双臂。
    /// 占位：真美术定稿后换成 10.2 的精神头四档加一档的姿态快照。越界钳到两端。**不画数字**（规格 10.6「无数字原则」）。
    public static func selfRating(_ value: Int) -> String {
        switch min(max(value, 1), 5) {
        case 1: "figure.cooldown"
        case 2: "figure.stand"
        case 3: "figure.walk"
        case 4: "figure.run"
        default: "figure.arms.open"
        }
    }
}
