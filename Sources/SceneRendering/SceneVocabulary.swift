import SceneEngine
import VitalsCore

/// SceneEngine's public `SpiritBand` under a name the nested `SceneVocabulary.SpiritBand` does not shadow (`SceneEngine.SpiritBand`
/// would name a member of the `SceneEngine` enum).
public typealias CurrentEnergyBand = SpiritBand

/// 场景的文字说法：accessoryInline 的坡度词（规格 10.6; since 2 December 2026, D-UI-24: "Downhill / Flat / Uphill / Very steep",
/// 「下坡 / 平地 / 上坡 / 很陡的坡」）、旁白标签与自评五档的读法。
/// 只有词，没有度量数字（规格 10.6「无数字原则」；测试逐字核对）。每个词两种语言（阶段 5 copy-en），语言由调用方给
///（视图里取 `EnvironmentValues.copyLanguage`）。
///
/// 阶段 6 Task 2（第 5 节「场景旁白」）：旁白补位置三档与精神头四档，读屏用户得到与看图同样的信息（不多不少）。体型不读
///（它是年龄差的画法，年龄只在「显示年龄」动作里给）。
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

    /// 小人此刻在做什么（Live Activity 页边的姿势小人、整画旁白里的那一段）：「小人在走路」/「Person walking」。
    public static func figureLabel(_ posture: Posture, language: CopyLanguage) -> String {
        Words.figure.text(language, ["posture": postureWord(posture, language: language)])
    }

    /// 小人走到坡上哪一段（旁白）：与 `SceneParameters.position` 同一尺度 u ∈ [0, 1]，不从步数重算。
    /// [0, 1/3) just setting out, [1/3, 2/3) halfway, [2/3, 1] nearly there (刚出发 / 走到半路 / 快到了)；越界钳到两端（NaN 按刚出发）。
    /// The words name the day's road, not a climb (until 2 December 2026 "halfway up" and "near the top", 快到坡顶): since Go's
    /// downhill (D-UI-24) the end of the road is not always its top.
    public static func positionWord(_ position: Double, language: CopyLanguage) -> String {
        self.position(PositionBand(position)).text(language)
    }

    /// 精神头（旁白）：按四档（规格 10.2 轴二，`SceneConstants.Scene.SpiritByTier`）。参数总是四档之一；万一不是，按眼睛高光最近的一档。
    public static func spiritWord(_ spirit: Spirit, language: CopyLanguage) -> String {
        self.spirit(SpiritBand(spirit)).text(language)
    }

    /// The spirit word for the band of a current-energy reading (LP4 Step C, SceneEngine 3.11.0): the same four words.
    public static func spiritWord(_ band: CurrentEnergyBand, language: CopyLanguage) -> String {
        self.spirit(SpiritBand(band)).text(language)
    }

    /// The spirit part of the label (LP4 Step C): from the reading when the parameters carry one (the band's word; "not known yet"
    /// when unknown or not assessed, never "steady", although the picture draws the Steady vector), else the legacy inference from
    /// the render vector (`.morningTier` snapshots, snapshots before 3.11.0, illustrations). A predicted band reads like a reported
    /// one: the picture does not tell them apart either, and the Energy readout says "estimated".
    public static func spiritWord(for parameters: SceneParameters, language: CopyLanguage) -> String {
        guard let reading = parameters.spiritReading else { return spiritWord(parameters.spirit, language: language) }
        guard let band = reading.band else { return Words.spiritUnknown.text(language) }
        return spiritWord(band, language: language)
    }

    /// How old the person in the picture looks today (the daily age's phase 2, SceneEngine 3.12.0), in the words of You today: "like a
    /// kid", "like your usual self", "looking old". Never a number, never "younger" or "older" (body age's words).
    public static func figureAgeWord(_ level: FigureAgeLevel, language: CopyLanguage) -> String {
        figureAge(level).text(language)
    }

    /// 旁白读整张画：坡度词、天气、小人在做什么、走到哪一段、精神头、前方有无虚线、线稿态。 Since the daily age's phase 2 the day's age
    /// follows the spirit when the parameters carry one (`SceneParameters.figureAge`), so VoiceOver hears what the picture shows.
    /// While the figure is sketched (`figureSketch`) the position word is left out: since SceneEngine 3.10.0 (9 November 2026) the
    /// flag means the picture has none of today's data and the figure sits at the start, which is not data. Body-age calibration no
    /// longer sketches the figure, so its real position is read (closes LP5 audit gap G6 for the label; no change to this function).
    /// `walkStops` (14 November 2026, the action pruning): the moving figure stops now and then on this walk (it stands for a moment
    /// or sits on the ground, `FigurePoseSources.walkStops`), so a walking label says so after the age, once, for the whole walk:
    /// the label stays the same while he walks and while he stops, as the person's own walk goes on.
    public static func accessibilityLabel(for parameters: SceneParameters, language: CopyLanguage, walkStops: Bool = false) -> String {
        var parts = [slopeWord(parameters.slopeTier, language: language)]
        if let weather = parameters.weather, !parameters.sketch.contains(.emptySky) {
            parts.append(weatherWord(weather, language: language))
        }
        parts.append(figureLabel(parameters.posture, language: language))
        if !parameters.sketch.contains(.figureSketch) {
            parts.append(positionWord(parameters.position, language: language))
        }
        parts.append(spiritWord(for: parameters, language: language))
        if let level = parameters.figureAge {
            parts.append(figureAgeWord(level, language: language))
        }
        if walkStops, parameters.posture == .walking {
            parts.append(Words.walkStops.text(language))
        }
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

    /// What can be seen on the Home Screen widget whose road goes back under the person, and nothing more (1 January 2027, D-UI-35): the hill, the
    /// sky, the person and how old they look. Where they stand says nothing there, and the day's spirit is in none of its words: this is read where the
    /// system hides what is private.
    public static func livingLabel(for parameters: SceneParameters, language: CopyLanguage) -> String {
        var parts = [slopeWord(parameters.slopeTier, language: language)]
        if let weather = parameters.weather, !parameters.sketch.contains(.emptySky) {
            parts.append(weatherWord(weather, language: language))
        }
        parts.append(figureLabel(parameters.posture, language: language))
        if let level = parameters.figureAge {
            parts.append(figureAgeWord(level, language: language))
        }
        if parameters.sketch.contains(.dashedGround) {
            parts.append(Words.slopeNotSet.text(language))
        }
        return parts.joined(separator: Words.separator.text(language))
    }

    /// 自评一到五的读法（旁白与按钮标签；规格 10.5「从拖着腿到精神抖擞」）。越界钳到两端。How a focus session or a stretch of it was.
    public static func selfRatingWord(_ value: Int, language: CopyLanguage) -> String {
        rating(value).text(language)
    }

    /// An answer to "How do you feel?", one to five; out of range, the nearer end. A scale of its own since 25 December 2026 (D-UI-25):
    /// the session's words speak of energy, which is that sheet's next question.
    public static func feelingWord(_ value: Int, language: CopyLanguage) -> String {
        feeling(value).text(language)
    }

    /// 坡面虚线时的坡度说法（accessoryInline 与旁白共用：the dashed ground is drawn flat, Steady's, and "Flat" would pass for
    /// today's value，规格 10.6「绝不用旧值冒充今日值」）。
    public static func slopeNotSet(language: CopyLanguage) -> String {
        Words.slopeNotSet.text(language)
    }

    /// 全部词（目录测试逐条核对两种语言齐全、无数字、无禁用词）。
    public static var catalog: [CopyEntry] {
        var entries: [CopyEntry] = SlopeTier.allCases.map { CopyEntry("scene.slope.\($0.rawValue)", slope($0)) }
        entries += Weather.allCases.map { CopyEntry("scene.weather.\($0.rawValue)", weather($0)) }
        entries += Posture.allCases.map { CopyEntry("scene.posture.\($0.rawValue)", posture($0)) }
        entries += (1...5).map { CopyEntry("scene.rating.\($0)", rating($0)) }
        entries += (1...5).map { CopyEntry("scene.feeling.\($0)", feeling($0)) }
        entries += PositionBand.allCases.map { CopyEntry("scene.position.\($0.rawValue)", position($0)) }
        entries += SpiritBand.allCases.map { CopyEntry("scene.spirit.\($0.rawValue)", spirit($0)) }
        entries.append(CopyEntry("scene.spirit.unknown", Words.spiritUnknown))
        entries += FigureAgeLevel.allCases.map { CopyEntry("scene.figureAge.\($0.rawValue)", figureAge($0)) }
        return entries + [
            CopyEntry("scene.figure", Words.figure),
            CopyEntry("scene.projection", Words.projection),
            CopyEntry("scene.slopeNotSet", Words.slopeNotSet),
            CopyEntry("scene.figureSketch", Words.figureSketch),
            CopyEntry("scene.walkStops", Words.walkStops),
            CopyEntry("scene.separator", Words.separator),
        ]
    }

    // MARK: - 词表

    private static func slope(_ tier: SlopeTier) -> LocalizedCopy {
        switch tier {
        // The four kinds of slope (Roger, 2 December 2026: "下坡、平地、上坡和很陡坡"; D-UI-24).
        case .go: LocalizedCopy(en: "Downhill", zhHans: "下坡")
        case .steady: LocalizedCopy(en: "Flat", zhHans: "平地")
        case .care: LocalizedCopy(en: "Uphill", zhHans: "上坡")
        case .recover: LocalizedCopy(en: "Very steep", zhHans: "很陡的坡")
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

    private static func feeling(_ value: Int) -> LocalizedCopy {
        switch min(max(value, 1), 5) {
        case 1: LocalizedCopy(en: "Bad", zhHans: "很差")
        case 2: LocalizedCopy(en: "Not great", zhHans: "不太好")
        case 3: LocalizedCopy(en: "Okay", zhHans: "还行")
        case 4: LocalizedCopy(en: "Good", zhHans: "挺好")
        default: LocalizedCopy(en: "Great", zhHans: "很好")
        }
    }

    /// 位置三档（旁白）。
    private enum PositionBand: String, CaseIterable {
        case settingOut
        case halfway
        case nearlyThere

        /// 档界 1/3、2/3（裁定值，规格未给：三等分坡面；与 `ProgressBucket` 同一分法）。
        init(_ position: Double) {
            if !(position >= 1.0 / 3.0) {
                self = .settingOut
            } else {
                self = position < 2.0 / 3.0 ? .halfway : .nearlyThere
            }
        }
    }

    /// 精神头四档（旁白）. Since LP4 Step C (SceneEngine 3.11.0) they name the current-energy band (`SceneEngine.SpiritBand`), no
    /// longer this morning's tier; the render-vector inference below stays for parameters without a reading.
    private enum SpiritBand: String, CaseIterable {
        case high
        case steady
        case low
        case drained

        static let table: [(band: SpiritBand, spirit: Spirit)] = [
            (.high, SceneConstants.Scene.SpiritByTier.go),
            (.steady, SceneConstants.Scene.SpiritByTier.steady),
            (.low, SceneConstants.Scene.SpiritByTier.care),
            (.drained, SceneConstants.Scene.SpiritByTier.recover),
        ]

        init(_ band: CurrentEnergyBand) {
            switch band {
            case .high: self = .high
            case .steady: self = .steady
            case .low: self = .low
            case .drained: self = .drained
            }
        }

        init(_ spirit: Spirit) {
            if let exact = Self.table.first(where: { $0.spirit == spirit }) {
                self = exact.band
            } else {
                self = Self.table.min { abs($0.spirit.eyeBrightness - spirit.eyeBrightness) < abs($1.spirit.eyeBrightness - spirit.eyeBrightness) }?
                    .band ?? .steady
            }
        }
    }

    private static func position(_ band: PositionBand) -> LocalizedCopy {
        switch band {
        case .settingOut: LocalizedCopy(en: "just setting out", zhHans: "刚出发")
        case .halfway: LocalizedCopy(en: "halfway", zhHans: "走到半路")
        case .nearlyThere: LocalizedCopy(en: "nearly there", zhHans: "快到了")
        }
    }

    private static func spirit(_ band: SpiritBand) -> LocalizedCopy {
        switch band {
        case .high: LocalizedCopy(en: "spirits high", zhHans: "精神头足")
        case .steady: LocalizedCopy(en: "spirits steady", zhHans: "精神头平稳")
        case .low: LocalizedCopy(en: "spirits a bit low", zhHans: "精神头有点低")
        case .drained: LocalizedCopy(en: "spirits low", zhHans: "精神头很低")
        }
    }

    private static func figureAge(_ level: FigureAgeLevel) -> LocalizedCopy {
        switch level {
        case .child: LocalizedCopy(en: "like a kid", zhHans: "像个小孩")
        case .middle: LocalizedCopy(en: "like your usual self", zhHans: "和平常一样")
        case .old: LocalizedCopy(en: "looking old", zhHans: "有点显老")
        }
    }

    private enum Words {
        /// "Figure" is never the person's name in the app's English (D-UI-25): VoiceOver said "Figure walking" until 25 December 2026.
        static let figure = LocalizedCopy(en: "Person {posture}", zhHans: "小人{posture}")
        static let projection = LocalizedCopy(en: "dotted path ahead", zhHans: "前方有一段虚线")
        /// The app's word is the hill (D-UI-25); "Slope not set yet" until later on 25 December 2026. The Chinese always said 坡.
        static let slopeNotSet = LocalizedCopy(en: "Hill not set yet", zhHans: "坡还没定")
        static let figureSketch = LocalizedCopy(en: "person still a sketch", zhHans: "小人还是线稿")
        /// The walk's stops (the action pruning, 14 November 2026): the figure stands for a moment or sits down now and then.
        static let walkStops = LocalizedCopy(en: "stopping for a rest now and then", zhHans: "走一阵歇一会儿")
        static let separator = LocalizedCopy(en: ", ", zhHans: "，")
        /// LP4 Step C: no energy answer is valid and the body gives no estimate (no forecast), or line art (design §4.4).
        static let spiritUnknown = LocalizedCopy(en: "spirits not known yet", zhHans: "精神头还不知道")
    }
}
