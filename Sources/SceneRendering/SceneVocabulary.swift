import SceneEngine

/// 场景的文字说法：accessoryInline 的坡度词（规格 10.6「平地 / 缓坡 / 上坡 / 陡坡」）、旁白标签与自评五档的读法。
/// 只有词，没有度量数字（规格 10.6「无数字原则」；测试逐字核对）。
public enum SceneVocabulary {

    public static func slopeWord(_ tier: SlopeTier) -> String {
        switch tier {
        case .flat: "平地"
        case .gentle: "缓坡"
        case .uphill: "上坡"
        case .steep: "陡坡"
        }
    }

    public static func weatherWord(_ weather: Weather) -> String {
        switch weather {
        case .clear: "晴"
        case .cloudy: "多云"
        case .rain: "下雨"
        }
    }

    /// 规格 10.2「轴三：姿态」五套骨架的说法。
    public static func postureWord(_ posture: Posture) -> String {
        switch posture {
        case .standing: "站着看路"
        case .walking: "在走路"
        case .reading: "坐着读书"
        case .running: "在跑步"
        case .resting: "歇着"
        }
    }

    /// 旁白读整张画：坡度词、天气、小人在做什么、前方有无虚线、线稿态。
    public static func accessibilityLabel(for parameters: SceneParameters) -> String {
        var parts = [slopeWord(parameters.slopeTier)]
        if let weather = parameters.weather, !parameters.sketch.contains(.emptySky) {
            parts.append(weatherWord(weather))
        }
        parts.append("小人" + postureWord(parameters.posture))
        if parameters.projectedPosition != nil {
            parts.append("前方有一段虚线")
        }
        if parameters.sketch.contains(.dashedGround) {
            parts.append("坡还没定")
        }
        if parameters.sketch.contains(.figureSketch) {
            parts.append("小人还是线稿")
        }
        return parts.joined(separator: "，")
    }

    /// 自评一到五的读法（旁白与按钮标签；规格 10.5「从拖着腿到精神抖擞」）。越界钳到两端。
    public static func selfRatingWord(_ value: Int) -> String {
        switch min(max(value, 1), 5) {
        case 1: "拖着腿"
        case 2: "有点累"
        case 3: "还行"
        case 4: "挺好"
        default: "精神抖擞"
        }
    }
}
