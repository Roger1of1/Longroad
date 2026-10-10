import Experiment
import Foundation
import VitalsCore

/// 方法页个人实验一节的句子（规格 9.3，阶段 6 裁定 R-P6-13；方法页 `ExperimentResultsSection` 只排版）。两种语言，方法页口径：统计术语允许
///（statistics 表不查），过 wellness 与 tone 表；数字只来自占位符（读段数 n、门槛、天数、分钟），日期由视图按语言环境排（`Text(_:format:)`）。
///
/// - 因子名：「走动段长短」「读段长短」（与方法页正文、周报同一套叫法）。
/// - 四态原话（规格 9.3；阶段 7 Task 9 起四态）：「还在观察 (n/60)」「看起来有帮助」「可能反效果」「大概没差别」。n 够了门槛仍在观察时
///   不再写「n/60」（那个分母已经没有意义），改写读段数，并说为什么还不下结论（原因或「结果还不明朗」）。
/// - 定案写赢家（多动 = 走动 10 分钟 / 读段 25 分钟；少动 = 5 / 50），并说是哪一边的结论；一年回表如实说。日期在视图里随结论显示。
/// - 「有帮助」指多动的一档：运行中先说一句，免得把「有帮助」读成「实验本身有帮助」。
/// - 不点名设备：只戴 Apple Watch 的用户同样看这一页（阶段 6 附录 C）。
public enum ExperimentCopy {

    // MARK: 因子与选项

    static let walkLength = LocalizedCopy(en: "Walk break length", zhHans: "走动段长短")
    static let readingInterval = LocalizedCopy(en: "Reading block length", zhHans: "读段长短")
    static let walkOption = LocalizedCopy(en: "{minutes}-minute walk breaks", zhHans: "走动 {minutes} 分钟")
    static let readingOption = LocalizedCopy(en: "{minutes}-minute reading blocks", zhHans: "读段 {minutes} 分钟")

    // MARK: 状态（一行）

    static let observing = LocalizedCopy(en: "Still watching ({n}/{needed})", zhHans: "还在观察（{n}/{needed}）")
    static let observingPastThreshold = LocalizedCopy(
        en: "Still watching ({n} reading blocks so far)",
        zhHans: "还在观察（已有 {n} 个读段）"
    )
    static let helps = LocalizedCopy(en: "Looks like it helps", zhHans: "看起来有帮助")
    static let possiblyOpposite = LocalizedCopy(en: "Possibly the opposite", zhHans: "可能反效果")
    static let probablyNoDifference = LocalizedCopy(en: "Probably no difference", zhHans: "大概没差别")
    static let settled = LocalizedCopy(en: "Settled: {option}", zhHans: "已定案：{option}")
    static let backToTable = LocalizedCopy(
        en: "No call after a full year, so this went back to your rhythm table",
        zhHans: "满一年没有定案，回到节奏表"
    )

    // MARK: 说明（状态下面的小字）

    static let reasonNotEnoughDays = LocalizedCopy(
        en: "Reading blocks need to span at least {days} days before anything is called.",
        zhHans: "有读段的日子满 {days} 天才下结论。"
    )
    static let reasonAttrition = LocalizedCopy(
        en: "How often blocks get finished or rated differs between the two options, so no call yet.",
        zhHans: "两档之间读完或自评的比例不一样，先不下结论。"
    )
    static let reasonDecaying = LocalizedCopy(
        en: "The effect over the last four weeks is fading, so no call yet.",
        zhHans: "近四周的效应在减弱，先不下结论。"
    )
    static let notClearYet = LocalizedCopy(
        en: "There are enough reading blocks, but the result isn't clear yet.",
        zhHans: "读段够了，但结果还不明朗。"
    )
    static let settledMoreActive = LocalizedCopy(
        en: "Two weekly looks in a row found the more active option helps.",
        zhHans: "连续两周的分析都是多动的一档有帮助。"
    )
    static let settledLessActive = LocalizedCopy(
        en: "Two weekly looks in a row found no gain from the more active option, so the less active one stays.",
        zhHans: "连续两周的分析都看不出多动的一档更好，所以留用少动的一档。"
    )
    static let recentlyWeakening = LocalizedCopy(en: "Weaker over the last four weeks.", zhHans: "近四周减弱。")

    // MARK: 整体（一节开头）

    static let intro = LocalizedCopy(
        en: "Each factor is randomized on its own. \"Helps\" means the more active option, a longer walk break or a shorter reading block, got better ratings for the block that followed.",
        zhHans: "两个因子各自随机。「有帮助」指多动的一档（走得久一些，或读得短一些就起身）之后那一段的自评更高。"
    )
    static let off = LocalizedCopy(
        en: "The experiment is off in Settings, so no new sessions are randomized.",
        zhHans: "个人实验已在设置里关掉，新的会话不再随机。"
    )
    static let offSettledKept = LocalizedCopy(
        en: "Results already settled still set your default rhythm.",
        zhHans: "已定下的结果仍是你的默认节奏。"
    )
    static let notStarted = LocalizedCopy(
        en: "No weekly look yet. The first one comes after a week with reading focus sessions.",
        zhHans: "还没有周分析。有读书专注的一周过后会有第一次。"
    )
    static let unavailable = LocalizedCopy(
        en: "The latest weekly look couldn't be read. The next one will try again.",
        zhHans: "最近一次周分析读不出来，下一次会再试。"
    )

    // MARK: 目录

    /// 全部句子（目录测试逐条核对两种语言齐全、占位符配对、禁用词、数字只来自占位符）。
    public static var catalog: [CopyEntry] {
        [
            CopyEntry("experiment.factor.walkLength", walkLength),
            CopyEntry("experiment.factor.readingInterval", readingInterval),
            CopyEntry("experiment.option.walkLength", walkOption),
            CopyEntry("experiment.option.readingInterval", readingOption),
            CopyEntry("experiment.status.observing", observing),
            CopyEntry("experiment.status.observingPastThreshold", observingPastThreshold),
            CopyEntry("experiment.status.helps", helps),
            CopyEntry("experiment.status.possiblyOpposite", possiblyOpposite),
            CopyEntry("experiment.status.probablyNoDifference", probablyNoDifference),
            CopyEntry("experiment.status.settled", settled),
            CopyEntry("experiment.status.backToTable", backToTable),
            CopyEntry("experiment.note.notEnoughDays", reasonNotEnoughDays),
            CopyEntry("experiment.note.attrition", reasonAttrition),
            CopyEntry("experiment.note.decaying", reasonDecaying),
            CopyEntry("experiment.note.notClearYet", notClearYet),
            CopyEntry("experiment.note.settledMoreActive", settledMoreActive),
            CopyEntry("experiment.note.settledLessActive", settledLessActive),
            CopyEntry("experiment.note.recentlyWeakening", recentlyWeakening),
            CopyEntry("experiment.summary.intro", intro),
            CopyEntry("experiment.summary.off", off),
            CopyEntry("experiment.summary.offSettledKept", offSettledKept),
            CopyEntry("experiment.summary.notStarted", notStarted),
            CopyEntry("experiment.summary.unavailable", unavailable),
        ]
    }

    // MARK: - 渲染

    /// 一节开头的句子：关闭 / 还没开始 / 读不出来各一句（关闭且有定案的因子时多一句「已定下的仍生效」）；运行中先说「有帮助」指什么。
    public static func summary(_ display: ExperimentDisplay, language: CopyLanguage) -> [String] {
        switch display.availability {
        case .off: ([off] + (display.factors.contains(where: isSettled) ? [offSettledKept] : [])).map { $0.text(language) }
        case .notStarted: [notStarted.text(language)]
        case .running: [intro.text(language)]
        case .unavailable: [unavailable.text(language)]
        }
    }

    /// 因子名。
    public static func factorName(_ factor: ExperimentFactor, language: CopyLanguage) -> String {
        switch factor {
        case .walkLength: walkLength.text(language)
        case .readingInterval: readingInterval.text(language)
        }
    }

    /// 因子的状态（一行）。
    public static func status(_ display: ExperimentFactorDisplay, language: CopyLanguage) -> String {
        switch display.status {
        case .observing(let n, let needed, _):
            if n < needed {
                return observing.text(language, ["n": count(n), "needed": count(needed)])
            }
            return observingPastThreshold.text(language, ["n": count(n)])
        case .helps:
            return helps.text(language)
        case .noDifferenceOrHarm:
            return possiblyOpposite.text(language)
        case .probablyNoDifference:
            return probablyNoDifference.text(language)
        case .settled(let mode, _):
            // 只会是 fixedHigh / fixedLow（`ExperimentDisplayBuilder`）；别的模式不是「定案」，按回表的说法兜底。
            guard let high = fixedLevel(mode) else { return backToTable.text(language) }
            return settled.text(language, ["option": option(display.factor, high: high, language: language)])
        case .backToTable:
            return backToTable.text(language)
        }
    }

    /// 状态下面的说明（可为空）：还在观察的原因、定案是哪一边的结论、近四周减弱（原因已是「在减弱」时不重复）。
    public static func notes(_ display: ExperimentFactorDisplay, language: CopyLanguage) -> [String] {
        var lines: [String] = []
        var mentionsDecay = false
        switch display.status {
        case .observing(let n, let needed, let reason):
            switch reason {
            case .some(.notEnoughDays):
                lines.append(reasonNotEnoughDays.text(language, ["days": count(ExperimentConstants.Analysis.minimumClaimDays)]))
            case .some(.attrition):
                lines.append(reasonAttrition.text(language))
            case .some(.decaying):
                lines.append(reasonDecaying.text(language))
                mentionsDecay = true
            case .none:
                if n >= needed { lines.append(notClearYet.text(language)) }
            }
        case .settled(let mode, _):
            if let high = fixedLevel(mode) {
                lines.append((high ? settledMoreActive : settledLessActive).text(language))
            }
        case .helps, .noDifferenceOrHarm, .probablyNoDifference, .backToTable:
            break
        }
        if display.recentlyWeakening, !mentionsDecay { lines.append(recentlyWeakening.text(language)) }
        return lines
    }

    // MARK: - 私有

    /// 已定案（固定为赢家）；一年回表的不算——回表用的是节奏表，不是实验的结果。
    private static func isSettled(_ display: ExperimentFactorDisplay) -> Bool {
        if case .settled = display.status { return true }
        return false
    }

    /// 定案的赢家是不是多动的一档；不是定案模式为 nil。
    private static func fixedLevel(_ mode: FactorMode) -> Bool? {
        switch mode {
        case .fixedHigh: true
        case .fixedLow: false
        case .randomized, .tableDefault: nil
        }
    }

    /// 赢家的说法（分钟取 `ExperimentFactor.minutes(high:)`）。
    private static func option(_ factor: ExperimentFactor, high: Bool, language: CopyLanguage) -> String {
        let template = switch factor {
        case .walkLength: walkOption
        case .readingInterval: readingOption
        }
        return template.text(language, ["minutes": count(factor.minutes(high: high))])
    }

    private static func count(_ value: Int) -> String {
        String(value)
    }
}
