#if LONGROAD_MOTION_TEST
import Foundation
import os
import SceneRendering
import Storage
import VitalsCore
import WidgetCore

/// The tester's line (the Internal build alone): what the drawn widget is doing, and whatever may change how the system draws it. It stands
/// nowhere on the picture: VoiceOver speaks it after the picture's own words, and the simulator check finds the widget by its ▶ or ■
/// (UITests/WidgetSimCheckTests.swift).
///
/// "▶ moving old.walk at 43.2 s · 120 timers · full color · Low Power on".
struct DrawnFilmDiagnostic {
    /// nil: he cannot be drawn, and the painted scene stands in.
    let picture: DrawnFilmPicture?
    let environment: DrawnFigureMotion.Environment
    let entry: DrawnFilmTimelineEntry

    @MainActor
    func line(_ language: CopyLanguage) -> String {
        var parts: [String] = [state(language)]
        if let picture {
            parts[0] += " " + playing
            if picture.still == nil, picture.timers > 0 {
                parts.append(LocalizedCopy(en: "\(picture.timers) timers", zhHans: "\(picture.timers) 个计时器").text(language))
            }
        }
        parts.append(rendering.text(language))
        parts += flags.map { $0.text(language) }
        return parts.joined(separator: " · ")
    }

    /// What the picture showed, for the stopwatch.
    @MainActor
    var shown: DrawnFigureStopwatch.Picture {
        guard let picture else { return .still }
        if picture.still == .startingUp { return .firstFrame }
        return picture.still == nil && picture.timers > 0 && !picture.isAnEmptyRoad ? .moving : .still
    }

    /// Whose film, and where in it the entry begins.
    private var playing: String {
        guard let film = entry.film else { return "" }
        switch film.shows {
        case .still(let posture): return film.age.rawValue + "." + posture.rawValue
        case .changes(let change): return change.leaves.rawValue + " goes and " + film.age.rawValue + " comes"
        case .nobody: return "nobody, before " + film.age.rawValue
        case .film(let place):
            let tenth: Int = DrawnFilmTable.film?.channel(film.age, place.channel)?.tenth(place.passed(at: film.at)) ?? 0
            return film.age.rawValue + "." + place.channel + " at \(tenth / 10).\(tenth % 10) s"
        }
    }

    @MainActor
    private func state(_ language: CopyLanguage) -> String {
        guard let picture else { return LocalizedCopy(en: "■ painted scene", zhHans: "■ 画的场景").text(language) }
        guard let still = picture.still else {
            // For a moment nobody is there; and at the very end of a timeline he waits for the system in one picture.
            guard !picture.isAnEmptyRoad else { return LocalizedCopy(en: "■ an empty road", zhHans: "■ 路上没人").text(language) }
            guard picture.timers > 0 else { return LocalizedCopy(en: "■ waits for the system", zhHans: "■ 在等系统").text(language) }
            return LocalizedCopy(en: "▶ moving", zhHans: "▶ 在动").text(language)
        }
        return LocalizedCopy(en: "■ still: \(Self.reason(still).en)", zhHans: "■ 静止：\(Self.reason(still).zhHans)").text(language)
    }

    private static func reason(_ still: DrawnFigureMotion.Still) -> LocalizedCopy {
        switch still {
        case .switchedOff: LocalizedCopy(en: "turned off", zhHans: "关了")
        case .reduceMotion: LocalizedCopy(en: "Reduce Motion on", zhHans: "开了减弱动态效果")
        case .luminanceReduced: LocalizedCopy(en: "dimmed", zhHans: "变暗")
        case .startingUp: LocalizedCopy(en: "moves in a moment", zhHans: "马上就动")
        case .fontsMissing(let count): LocalizedCopy(en: "\(count) fonts missing", zhHans: "缺 \(count) 个字体")
        }
    }

    private var rendering: LocalizedCopy {
        switch environment.rendering {
        case .fullColor: LocalizedCopy(en: "full color", zhHans: "全彩")
        case .accented: LocalizedCopy(en: "tinted", zhHans: "着色")
        case .vibrant: LocalizedCopy(en: "one ink", zhHans: "单色")
        }
    }

    /// Whatever else the system's timers may care about, the touch he answers (which the simulator check waits for) and what a tester picked;
    /// none of it is a reason to stand still.
    private var flags: [LocalizedCopy] {
        var flags: [LocalizedCopy] = []
        if environment.lowPower { flags.append(LocalizedCopy(en: "Low Power on", zhHans: "低电量模式")) }
        if !environment.showsContainerBackground { flags.append(LocalizedCopy(en: "StandBy", zhHans: "待机显示")) }
        if entry.film?.look.scene.placeholder != nil { flags.append(LocalizedCopy(en: "no data", zhHans: "没有数据")) }
        if let row = entry.answers { flags.append(LocalizedCopy(en: "answers touch \(row)", zhHans: "在回应第 \(row) 次点击")) }
        switch entry.weight {
        case .whole: break
        case .stillGround: flags.append(LocalizedCopy(en: "lighter: still ground", zhHans: "减轻了：地面不动"))
        case .oneEntry: flags.append(LocalizedCopy(en: "lighter: one entry", zhHans: "减到最轻：只有一段"))
        }
        if let pick = entry.pick { flags.append(LocalizedCopy(en: "picked: \(pick.rawValue)", zhHans: "设置里选的：\(pick.rawValue)")) }
        return flags
    }
}

/// What each timeline gives the system, entry by entry, in the widget's log (subsystem com.longroad.app.widget, category drawn-film): with these lines
/// and the film's table the simulator's check knows what has to be on the screen at every tenth of a second, and holds its recording to that
/// (tools/widget-sim-check/recording.py). They name how old he looks, so the Internal build alone writes them.
enum DrawnFilmLog {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "drawn-film")

    static func keep(_ entries: [DrawnFilmTimelineEntry], of widget: DrawnFigureWidgetName) {
        for line in DrawnFilmEntry.lines(entries.compactMap(\.film)) {
            logger.notice("entry \(widget.full, privacy: .public) \(line, privacy: .public)")
        }
    }
}

/// What a tester has picked in the Settings, "Widget clip (beta)": what he does or a layer left out, whatever the day (`DrawnFilmPick`).
enum DrawnFilmPickSwitch {
    /// The App Group key the app writes (`DrawnFigureClipPreviewSetting`).
    static let key = "LongroadDrawnFigureClip"

    static var pick: DrawnFilmPick? {
        UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)?.string(forKey: key).flatMap(DrawnFilmPick.init(rawValue:))
    }
}
#endif
