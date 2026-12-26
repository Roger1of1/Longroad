#if LONGROAD_FREE && LONGROAD_MOTION_TEST
import Foundation
import Storage
import VitalsCore
import WidgetCore

/// The tester's line (the Internal build alone): what the drawn widget is doing, and whatever may change how the system draws it. It stands
/// nowhere on the picture: VoiceOver speaks it after the picture's own words, and the simulator check finds the widget by its ▶ or ■
/// (UITests/WidgetSimCheckTests.swift).
///
/// "▶ child.walk · 120 texts · 34 more at a touch · full color · Low Power on".
struct DrawnFigureDiagnostic {
    /// nil: he cannot be drawn, and the painted scene stands in.
    let picture: DrawnFigurePicture?
    let environment: DrawnFigureMotion.Environment
    let entry: DrawnFigureEntry

    @MainActor
    func line(_ language: CopyLanguage) -> String {
        var parts: [String] = [state(language)]
        if let picture {
            let minute: DrawnFigureMinute = picture.minute
            let doing: String = minute.doing(at: entry.date)?.rawValue ?? ""
            parts[0] += " " + minute.age.rawValue + "." + doing
            if picture.still == nil {
                parts.append(LocalizedCopy(en: "\(minute.texts) texts", zhHans: "\(minute.texts) 个文字层").text(language))
            }
            if let more = picture.looking?.looks.texts {
                parts.append(LocalizedCopy(en: "\(more) more at a touch", zhHans: "点他时再加 \(more) 个").text(language))
            }
        }
        parts.append(rendering.text(language))
        parts += flags.map { $0.text(language) }
        return parts.joined(separator: " · ")
    }

    @MainActor
    private func state(_ language: CopyLanguage) -> String {
        guard let picture else { return LocalizedCopy(en: "■ painted scene", zhHans: "■ 画的场景").text(language) }
        guard let still = picture.still else { return LocalizedCopy(en: "▶ moving", zhHans: "▶ 在动").text(language) }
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
        if entry.scene.content.placeholder != nil { flags.append(LocalizedCopy(en: "no data", zhHans: "没有数据")) }
        if let row = entry.answers { flags.append(LocalizedCopy(en: "answers touch \(row)", zhHans: "在回应第 \(row) 次点击")) }
        if let pick = entry.pick { flags.append(LocalizedCopy(en: "picked: \(pick.rawValue)", zhHans: "设置里选的：\(pick.rawValue)")) }
        return flags
    }
}

/// What a tester has picked in the Settings, "Widget clip (beta)": what he does or a layer left out, whatever the day
/// (`DrawnFigureTesterPick`).
enum DrawnFigureClipPreviewSwitch {
    /// The App Group key the app writes (`DrawnFigureClipPreviewSetting`).
    static let key = "LongroadDrawnFigureClip"

    static var pick: DrawnFigureTesterPick? {
        UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)?.string(forKey: key).flatMap(DrawnFigureTesterPick.init(rawValue:))
    }
}
#endif
