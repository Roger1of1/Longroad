import SceneEngine
import VitalsCore

/// 场景的文字说法：accessoryInline 的坡度词（规格 10.6「平地 / 缓坡 / 上坡 / 陡坡」）、旁白标签与自评五档的读法。
/// 只有词，没有度量数字（规格 10.6「无数字原则」；测试逐字核对）。每个词两种语言（阶段 5 copy-en），语言由调用方给
///（视图里取 `EnvironmentValues.copyLanguage`）。
public enum SceneVocabulary {

    public static func slopeWord(_ tier: SlopeTier, language: CopyLanguage) -> String {
        slope(tier).text(language)
    }

    public static func weatherWord(_ weather: Weather, language: CopyLanguage) -> String {
        self.weather(weather).text(language)
    }

    /// 规格 10.2「轴三：姿态」五套骨架的说法。
    public static func postureWord(_ posture: Posture, language: CopyLanguage) -> String {
        self.posture(posture).text(language)
    }

    /// 小人此刻在做什么（Live Activity 的姿态快照、整画旁白里的那一段）：「小人在走路」/「Figure walking」。
    public static func figureLabel(_ posture: Posture, language: CopyLanguage) -> String {
        Words.figure.text(language, ["posture": postureWord(posture, language: language)])
    }

    /// 旁白读整张画：坡度词、天气、小人在做什么、前方有无虚线、线稿态。
    public static func accessibilityLabel(for parameters: SceneParameters, language: CopyLanguage) -> String {
        var parts = [slopeWord(parameters.slopeTier, language: language)]
        if let weather = parameters.weather, !parameters.sketch.contains(.emptySky) {
            parts.append(weatherWord(weather, language: language))
        }
        parts.append(figureLabel(parameters.posture, language: language))
        if parameters.projectedPosition != nil {
            parts.append(Words.projection.text(language))
        }
        if parameters.sketch.contains(.dashedGround) {
            parts.append(Words.slopeNotSet.text(language))
        }
        if parameters.sketch.contains(.figureSketch) {
            parts.append(Words.figureSketch.text(language))
        }
        return parts.joined(separator: Words.separator.text(language))
    }

    /// 自评一到五的读法（旁白与按钮标签；规格 10.5「从拖着腿到精神抖擞」）。越界钳到两端。
    public static func selfRatingWord(_ value: Int, language: CopyLanguage) -> String {
        rating(value).text(language)
    }

    /// 坡面虚线时的坡度说法（accessoryInline 与旁白共用：「缓坡」会冒充今日值，规格 10.6「绝不用旧值冒充今日值」）。
    public static func slopeNotSet(language: CopyLanguage) -> String {
        Words.slopeNotSet.text(language)
    }

    /// 全部词（目录测试逐条核对两种语言齐全、无数字、无禁用词）。
    public static var catalog: [CopyEntry] {
        SlopeTier.allCases.map { CopyEntry("scene.slope.\($0.rawValue)", slope($0)) }
            + Weather.allCases.map { CopyEntry("scene.weather.\($0.rawValue)", weather($0)) }
            + Posture.allCases.map { CopyEntry("scene.posture.\($0.rawValue)", posture($0)) }
            + (1...5).map { CopyEntry("scene.rating.\($0)", rating($0)) }
            + [
                CopyEntry("scene.figure", Words.figure),
                CopyEntry("scene.projection", Words.projection),
                CopyEntry("scene.slopeNotSet", Words.slopeNotSet),
                CopyEntry("scene.figureSketch", Words.figureSketch),
                CopyEntry("scene.separator", Words.separator),
            ]
    }

    // MARK: - 词表

    private static func slope(_ tier: SlopeTier) -> LocalizedCopy {
        switch tier {
        case .flat: LocalizedCopy(en: "Flat", zhHans: "平地")
        case .gentle: LocalizedCopy(en: "Gentle slope", zhHans: "缓坡")
        case .uphill: LocalizedCopy(en: "Uphill", zhHans: "上坡")
        case .steep: LocalizedCopy(en: "Steep", zhHans: "陡坡")
        }
    }

    private static func weather(_ weather: Weather) -> LocalizedCopy {
        switch weather {
        case .clear: LocalizedCopy(en: "Clear", zhHans: "晴")
        case .cloudy: LocalizedCopy(en: "Cloudy", zhHans: "多云")
        case .rain: LocalizedCopy(en: "Rain", zhHans: "下雨")
        }
    }

    private static func posture(_ posture: Posture) -> LocalizedCopy {
        switch posture {
        case .standing: LocalizedCopy(en: "standing, looking ahead", zhHans: "站着看路")
        case .walking: LocalizedCopy(en: "walking", zhHans: "在走路")
        case .reading: LocalizedCopy(en: "sitting and reading", zhHans: "坐着读书")
        case .running: LocalizedCopy(en: "running", zhHans: "在跑步")
        case .resting: LocalizedCopy(en: "resting", zhHans: "歇着")
        }
    }

    private static func rating(_ value: Int) -> LocalizedCopy {
        switch min(max(value, 1), 5) {
        case 1: LocalizedCopy(en: "Dragging", zhHans: "拖着腿")
        case 2: LocalizedCopy(en: "A bit tired", zhHans: "有点累")
        case 3: LocalizedCopy(en: "Okay", zhHans: "还行")
        case 4: LocalizedCopy(en: "Good", zhHans: "挺好")
        default: LocalizedCopy(en: "Full of energy", zhHans: "精神抖擞")
        }
    }

    private enum Words {
        static let figure = LocalizedCopy(en: "Figure {posture}", zhHans: "小人{posture}")
        static let projection = LocalizedCopy(en: "dotted path ahead", zhHans: "前方有一段虚线")
        static let slopeNotSet = LocalizedCopy(en: "Slope not set yet", zhHans: "坡还没定")
        static let figureSketch = LocalizedCopy(en: "figure still a sketch", zhHans: "小人还是线稿")
        static let separator = LocalizedCopy(en: ", ", zhHans: "，")
    }
}
