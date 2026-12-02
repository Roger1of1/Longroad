#if LONGROAD_FREE
import Foundation
import VitalsCore
import WidgetCore

/// The drawn-figure widgets' own words, compiled only into the Internal and Beta builds (`LONGROAD_FREE`): their names and
/// descriptions in the widget gallery and their diagnostic line. In WidgetCore, which every build links, until 20 November 2026
/// (the outside review's W-2: the public build carried the prototype's names and sentences, though nothing showed them); here
/// they are not in the Release build at all, and tools/check-release-harness.sh fails a Release build that holds them.
enum DrawnFigureCopy {
    /// The drawn-figure prototype's name and description in the widget gallery (D-UI-21). The name is the one Roger is given,
    /// written as the prototype's label rather than in title case.
    static let prototypeName = LocalizedCopy(en: "Longroad — drawn figure (prototype)", zhHans: "Longroad 手绘小人（原型）")
    static let prototypeDescription = LocalizedCopy(
        en: "The figure as a drawing: standing, sitting or catching its breath, as your day goes.",
        zhHans: "画出来的小人：随你的状态站着、坐着或歇口气。"
    )

    /// The motion test's name and description in the widget gallery (the night of 18 November 2026, `MotionTestWidget`): the
    /// drawn figure always playing on a plain sky, so a look tells whether the Home Screen plays it at all.
    static let motionTestName = LocalizedCopy(en: "Longroad — motion test (MVP)", zhHans: "Longroad 动画测试（MVP）")
    static let motionTestDescription = LocalizedCopy(
        en: "A test: the drawn figure walks without stopping, to see whether the Home Screen plays it.",
        zhHans: "测试：手绘小人一直走，看主屏幕能不能播。"
    )
}

/// The line the Internal and Beta builds' drawn-figure widgets write at an edge (the night of 18 November 2026; Roger,
/// after TestFlight 1953.2: "widget还是没动，这个问题注意"): what the widget is doing and why, in plain words in the widget's
/// language, so a look at the phone tells the cause when the figure does not move. Written by the drawn prototype and by the
/// motion test (which starts with "TEST").
///
/// `▶ walk loop · 20 lanes · full colour` (a clip plays, on so many relay lanes), `▶ minute: child tired idle seat · 26 lanes
/// (5 held) · full colour` (a cycle plays, 2 December 2026: its relay and hold lanes), `■ still: seated has no loop yet · full
/// colour` (the still, and why), `■ first frame: moves in a moment` (a cold start's first second, the clip's first frame), then
/// the rendering mode and what else might slow or stop the system's timers (Low Power Mode, StandBy, Reduce Motion where the
/// motion test plays through it), and, for the prototype, when the picture is not the app's scene but a
/// placeholder (no snapshot yet, an old one, the store unreadable: then the widget is not in step with the app, and says why).
/// Not copy in the catalog's sense: never in a public build, so it lives outside `WidgetCopy` and its rules (it may name a
/// count and a setting). In WidgetCore until 20 November 2026 (the review's W-2), with its tests; the decisions it words stay
/// there and are tested (`DrawnFigureMotion`).
struct DrawnFigureDiagnostic: Equatable {

    enum Subject: Equatable {
        /// The drawn-figure prototype: the scene with the drawn figure.
        case prototype
        /// The motion test: sequence A (or the walk loop) alone on a plain sky.
        case motionTest
    }

    let subject: Subject
    /// What the widget draws (`DrawnFigureMotion.resolve`).
    let decision: DrawnFigureMotion.Decision
    let environment: DrawnFigureMotion.Environment
    /// The prototype draws the rig's figure: its drawing (the still) could not be read from the bundle.
    var stillMissing: Bool = false
    /// The prototype's entry is a placeholder (`SceneWidgetEntry.placeholder`), not the app's scene.
    var placeholder: SceneWidgetPlaceholder?
    /// The sequence that plays is cut together from the drawn loops (`DrawnFigureLoops.Clip.assembledFromLoops`).
    var assembledFromLoops: Bool = false
    /// The sequence the drawing would play and why it cannot (a loop or the still is drawn instead).
    var sequenceMissing: SequenceMissing?
    /// The relay lanes the clip that plays has (three timers each; the review's W-7: the line says how many the phone draws); a
    /// cycle's relay and hold lanes together.
    var lanes: Int?
    /// The hold lanes among them (a cycle's, 2 December 2026: one picture and two timers each).
    var holdLanes: Int?
    /// A cold start's still (`DrawnFigureMotion.Still.startingUp`) is the clip's own first frame (27 November 2026,
    /// `DrawnFigureStartFrame`; a pack's too since 28 November 2026), not the drawing's still or the painted scene's rig: the line
    /// says which, so a look at the phone tells them apart.
    var firstFrame: Bool = false
    /// The age clip was picked in the beta Settings (`DrawnFigureClipPreviewSwitch`), not chosen by the day.
    var clipChosen: Bool = false

    /// A sequence the bundle cannot play (19 November 2026): which, and what the bundle holds for it.
    struct SequenceMissing: Equatable {
        let name: DrawnFigureSequenceName
        let availability: DrawnFigureMotion.Availability
    }

    /// The line in `language`: the state, the lanes, the rendering mode, then the flags, joined by " · ".
    func line(_ language: CopyLanguage) -> String {
        var parts: [String] = [state(language)]
        if let lanes, let holdLanes {
            parts.append(Self.pick(language, en: "\(lanes) lanes (\(holdLanes) held)", zh: "\(lanes) 条车道（\(holdLanes) 条长停）"))
        } else if let lanes {
            parts.append(Self.pick(language, en: "\(lanes) lanes", zh: "\(lanes) 条车道"))
        }
        parts.append(Self.rendering(environment.rendering, language))
        parts += flags(language)
        let line: String = parts.joined(separator: " · ")
        guard subject == .motionTest else { return line }
        return Self.pick(language, en: "TEST ", zh: "测试 ") + line
    }

    /// What is drawn: the clip playing, the still and why, or the rig's figure.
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
        case .playPack(let pack):
            return Self.pick(language, en: "▶ \(Self.word(pack, .en)) loop", zh: "▶ \(Self.word(pack, .zhHans))循环在播")
        case .playCycle(let pack):
            return Self.pick(language, en: "▶ minute: \(Self.word(pack, .en))", zh: "▶ 一分钟循环：\(Self.word(pack, .zhHans))")
        case .still(.startingUp) where firstFrame:
            return Self.pick(language, en: "■ first frame: moves in a moment", zh: "■ 第一帧：马上就动")
        case .still(let reason):
            return Self.pick(language, en: "■ still: ", zh: "■ 静止：") + Self.reason(reason, language)
        }
    }

    /// Whatever else in the environment the system's timers may care about. Reduce Motion only where it did not stop the clip;
    /// Always-On only where it is not the reason already.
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
        if clipChosen {
            flags.append(Self.pick(language, en: "picked in Settings", zh: "设置里选的"))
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
        case .switchedOff:
            pick(language, en: "turned off in Settings", zh: "设置里关掉了")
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
        case .startingUp:
            pick(language, en: "starting, moves in a moment", zh: "刚启动，马上就动")
        case .noPack(let pack):
            pick(language, en: "\(word(pack, .en)) has no loop yet", zh: "\(word(pack, .zhHans))还没有循环")
        case .packFontsMissing(let pack, let count):
            pick(language, en: "\(count) \(word(pack, .en)) loop font(s) not loaded", zh: "\(word(pack, .zhHans))循环有 \(count) 个字体没装上")
        case .noCycle(let pack):
            pick(language, en: "\(word(pack, .en)) has no minute yet", zh: "\(word(pack, .zhHans))还没有一分钟循环")
        case .cycleFontsMissing(let pack, let count):
            pick(language, en: "\(count) \(word(pack, .en)) minute font(s) not loaded", zh: "\(word(pack, .zhHans))一分钟循环有 \(count) 个字体没装上")
        }
    }

    /// A pack's name in plain words: the body and what it does ("grown-up walk", "老人坐着"); an action without words here by its
    /// name in the table (actions are open).
    static func word(_ pack: DrawnFigurePack, _ language: CopyLanguage) -> String {
        let age: String
        switch pack.age {
        case .child: age = pick(language, en: "child", zh: "小孩")
        case .middle: age = pick(language, en: "grown-up", zh: "大人")
        case .old: age = pick(language, en: "old-timer", zh: "老人")
        }
        let words: [DrawnFigureAction: (en: String, zh: String)] = [
            .walk: ("walk", "走路"), .stand: ("stand", "站立"), .seat: ("seat", "坐着"), .run: ("run", "跑步"),
            .tell: ("tell", "累的小动作"), .tiredSeat: ("tired seat", "累了坐着"), .recover: ("recovering", "运动后缓一缓"),
            .idleSeat: ("idle seat", "坐着歇"), .idleStand: ("idle stand", "站着歇"), .idleTiredSeat: ("tired idle seat", "累了坐着歇"),
            .idleTiredStand: ("tired idle stand", "累了站着歇"),
        ]
        let found: (en: String, zh: String)? = words[pack.action]
        let action: String = found.map { pick(language, en: $0.en, zh: $0.zh) } ?? pack.action.rawValue
        return language == .zhHans ? age + action : age + " " + action
    }

    /// The loop's name in plain words: the drawing it is for.
    static func word(_ name: DrawnFigureLoopName, _ language: CopyLanguage) -> String {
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
    static func word(_ name: DrawnFigureSequenceName, _ language: CopyLanguage) -> String {
        switch name {
        case .walkStopStretch: pick(language, en: "walk, stop, stretch", zh: "走-停-伸懒腰")
        case .tiredYawn: pick(language, en: "tired yawn", zh: "累了打哈欠")
        }
    }

    /// The rendering mode in plain words.
    static func rendering(_ rendering: DrawnFigureMotion.Environment.Rendering, _ language: CopyLanguage) -> String {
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
#endif
