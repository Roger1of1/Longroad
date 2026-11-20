import Foundation
import VitalsCore

/// The line the Internal and Beta builds' drawn-figure widgets write at their bottom edge (the night of 18 November 2026; Roger,
/// after TestFlight 1953.2: "widget还是没动，这个问题注意"): what the widget is doing and why, in plain words in the widget's
/// language, so a look at the phone tells the cause when the figure does not move. Written by the drawn prototype
/// ("Longroad — drawn figure (prototype)") and by the motion test ("Longroad — motion test (MVP)", which starts with "TEST").
///
/// `▶ walk loop · full colour` (a loop plays), `■ still: seated has no loop yet · full colour` (the still, and why), then the
/// rendering mode and what else might slow or stop the system's timers (Low Power Mode, StandBy, Reduce Motion where the motion
/// test plays through it), and, for the prototype, when the picture is not the app's scene but a placeholder (no snapshot yet,
/// an old one, the store unreadable: then the widget is not in step with the app, and says why). Not copy: never in a public build, so it lives outside `WidgetCopy` and its rules (it may name a
/// count and a setting).
public struct DrawnFigureDiagnostic: Sendable, Equatable {

    public enum Subject: Sendable, Equatable {
        /// The drawn-figure prototype: the scene with the drawn figure.
        case prototype
        /// The motion test: the walk loop alone on a plain sky.
        case motionTest
    }

    public let subject: Subject
    /// What the widget draws (`DrawnFigureMotion.resolve`).
    public let decision: DrawnFigureMotion.Decision
    public let environment: DrawnFigureMotion.Environment
    /// The prototype draws the rig's figure: its drawing (the still) could not be read from the bundle.
    public let stillMissing: Bool
    /// The prototype's entry is a placeholder (`SceneWidgetEntry.placeholder`), not the app's scene.
    public let placeholder: SceneWidgetPlaceholder?
    /// The sequence that plays is cut together from the drawn loops (`DrawnFigureLoops.Sequence.assembledFromLoops`).
    public let assembledFromLoops: Bool
    /// The sequence the drawing would play and why it cannot (a loop or the still is drawn instead).
    public let sequenceMissing: SequenceMissing?

    /// A sequence the bundle cannot play (19 November 2026): which, and what the bundle holds for it.
    public struct SequenceMissing: Sendable, Equatable {
        public let name: DrawnFigureSequenceName
        public let availability: DrawnFigureMotion.Availability

        public init(name: DrawnFigureSequenceName, availability: DrawnFigureMotion.Availability) {
            self.name = name
            self.availability = availability
        }
    }

    public init(
        subject: Subject, decision: DrawnFigureMotion.Decision, environment: DrawnFigureMotion.Environment, stillMissing: Bool = false,
        placeholder: SceneWidgetPlaceholder? = nil, assembledFromLoops: Bool = false, sequenceMissing: SequenceMissing? = nil
    ) {
        self.subject = subject
        self.decision = decision
        self.environment = environment
        self.stillMissing = stillMissing
        self.placeholder = placeholder
        self.assembledFromLoops = assembledFromLoops
        self.sequenceMissing = sequenceMissing
    }

    /// The line in `language`: the state, the rendering mode, then the flags, joined by " · ".
    public func line(_ language: CopyLanguage) -> String {
        var parts: [String] = [state(language), Self.rendering(environment.rendering, language)]
        parts += flags(language)
        let line: String = parts.joined(separator: " · ")
        guard subject == .motionTest else { return line }
        return Self.pick(language, en: "TEST ", zh: "测试 ") + line
    }

    /// What is drawn: the loop playing, the still and why, or the rig's figure.
    private func state(_ language: CopyLanguage) -> String {
        if stillMissing, subject == .prototype {
            return Self.pick(language, en: "■ rig figure: the drawing is missing", zh: "■ 骨架小人：画读不出来")
        }
        switch decision {
        case .play(let name):
            return Self.pick(language, en: "▶ \(Self.word(name, .en)) loop", zh: "▶ \(Self.word(name, .zhHans))循环在播")
        case .playSequence(let name):
            let from: String = assembledFromLoops ? Self.pick(language, en: " (from loops)", zh: "（循环拼成）") : ""
            return Self.pick(language, en: "▶ sequence: \(Self.word(name, .en))", zh: "▶ 序列：\(Self.word(name, .zhHans))") + from
        case .still(let reason):
            return Self.pick(language, en: "■ still: ", zh: "■ 静止：") + Self.reason(reason, language)
        }
    }

    /// Whatever else in the environment the system's timers may care about. Reduce Motion only where it did not stop the loop
    /// (the motion test plays through it); Always-On only where it is not the reason already.
    private func flags(_ language: CopyLanguage) -> [String] {
        var flags: [String] = []
        if environment.lowPower {
            flags.append(Self.pick(language, en: "Low Power on", zh: "低电量模式"))
        }
        if environment.reduceMotion, decision != .still(.reduceMotion) {
            flags.append(Self.pick(language, en: "Reduce Motion on", zh: "开了减弱动态效果"))
        }
        if environment.luminanceReduced, decision != .still(.luminanceReduced) {
            flags.append(Self.pick(language, en: "dimmed", zh: "变暗"))
        }
        if !environment.showsContainerBackground {
            flags.append(Self.pick(language, en: "StandBy", zh: "待机显示"))
        }
        if subject == .prototype, let placeholder {
            flags.append(Self.placeholder(placeholder, language))
        }
        if let missing = sequenceMissing {
            flags.append(Self.sequenceMissing(missing, language))
        }
        return flags
    }

    /// Why a drawing's sequence does not play.
    private static func sequenceMissing(_ missing: SequenceMissing, _ language: CopyLanguage) -> String {
        let en: String = word(missing.name, .en)
        let zh: String = word(missing.name, .zhHans)
        switch missing.availability {
        case .ready: return pick(language, en: "sequence \(en) ready", zh: "序列\(zh)可播")
        case .noTable: return pick(language, en: "no sequence \(en): no table", zh: "没有序列\(zh)：缺循环表")
        case .notInTable: return pick(language, en: "no sequence \(en) in the table", zh: "循环表里没有序列\(zh)")
        case .fontsMissing(let count):
            return pick(language, en: "sequence \(en): \(count) font(s) not loaded", zh: "序列\(zh)有 \(count) 个字体没装上")
        }
    }

    /// Why the prototype's picture is not the app's scene.
    private static func placeholder(_ placeholder: SceneWidgetPlaceholder, _ language: CopyLanguage) -> String {
        switch placeholder {
        case .needsAppUpdate: pick(language, en: "not the app's scene: open the app to update", zh: "不是 app 的画面：打开 app 更新")
        case .noScene: pick(language, en: "not the app's scene: none written yet", zh: "不是 app 的画面：app 还没写")
        case .stale: pick(language, en: "not the app's scene: it is out of date", zh: "不是 app 的画面：画面过期了")
        case .unavailable: pick(language, en: "not the app's scene: its store cannot be read", zh: "不是 app 的画面：读不到数据")
        case .locked: pick(language, en: "not the app's scene: locked", zh: "不是 app 的画面：已锁定")
        }
    }

    private static func reason(_ reason: DrawnFigureMotion.Still, _ language: CopyLanguage) -> String {
        switch reason {
        case .reduceMotion:
            pick(language, en: "Reduce Motion is on", zh: "开了减弱动态效果")
        case .luminanceReduced:
            pick(language, en: "Always-On, dimmed", zh: "常亮显示变暗")
        case .family:
            pick(language, en: "no loop at this size", zh: "这个尺寸不放循环")
        case .noLoop(let name):
            pick(language, en: "\(word(name, .en)) has no loop yet", zh: "\(word(name, .zhHans))还没有循环")
        case .noTable:
            pick(language, en: "the loop table is missing", zh: "缺循环表")
        case .fontsMissing(let name, let count):
            pick(language, en: "\(count) \(word(name, .en)) loop font(s) not loaded", zh: "\(word(name, .zhHans))循环有 \(count) 个字体没装上")
        }
    }

    /// The loop's name in plain words: the drawing it is for.
    public static func word(_ name: DrawnFigureLoopName, _ language: CopyLanguage) -> String {
        switch name {
        case .walk: pick(language, en: "walk", zh: "走路")
        case .stand: pick(language, en: "stand", zh: "站立")
        case .standYawn: pick(language, en: "standing yawn", zh: "站着打哈欠")
        case .seated: pick(language, en: "seated", zh: "坐着")
        case .seatedYawn: pick(language, en: "seated yawn", zh: "坐着打哈欠")
        case .knees: pick(language, en: "hands on knees", zh: "扶膝喘气")
        }
    }

    /// The sequence's name in plain words: what the figure does in it.
    public static func word(_ name: DrawnFigureSequenceName, _ language: CopyLanguage) -> String {
        switch name {
        case .walkStopStretch: pick(language, en: "walk, stop, stretch", zh: "走-停-伸懒腰")
        case .tiredYawn: pick(language, en: "tired yawn", zh: "累了打哈欠")
        }
    }

    /// The rendering mode in plain words.
    public static func rendering(_ rendering: DrawnFigureMotion.Environment.Rendering, _ language: CopyLanguage) -> String {
        switch rendering {
        case .fullColor: pick(language, en: "full colour", zh: "全彩")
        case .accented: pick(language, en: "tinted or clear", zh: "着色或透明")
        case .vibrant: pick(language, en: "one ink (vibrant)", zh: "单色")
        }
    }

    private static func pick(_ language: CopyLanguage, en: String, zh: String) -> String {
        LocalizedCopy(en: en, zhHans: zh).text(language)
    }
}
