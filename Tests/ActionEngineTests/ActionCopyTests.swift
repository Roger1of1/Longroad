import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("文案、措辞轮换与 E 巩固句（规格 8.2 E、8.3、8.5、10.6；R-A17）")
struct ActionCopyTests {

    @Test("措辞轮换：同一动作相邻两次投放措辞不同并循环；E 巩固句按被巩固的动作分别轮换")
    func rotation() {
        // A 隔两天投放一次（不碰冷却），variant 0 → 1 → 0 → 1，相邻两次措辞不同。
        var issued: [IssuedAction] = []
        var texts: [String] = []
        for day in stride(from: 88, through: S.t, by: 3) {
            let decision = S.decide(S.with([.stepsDrift], through: day), issued: issued)
            #expect(decision.action == .walk && decision.isIssued)
            #expect(decision.variant == issued.count % 2, "\(day)")
            if let record = decision.issued { issued.append(record) }
            texts.append(decision.text(.zhHans) ?? "")
        }
        #expect(texts.count == 5)
        for (earlier, later) in zip(texts, texts.dropFirst()) {
            #expect(earlier != later)
        }
        #expect(texts[0] == texts[2] && texts[1] == texts[3])
        #expect(Set(texts) == ["今天走 15 分钟", "出门走 15 分钟"])

        // 60 天回看：上一次 A 在 t − 60（窗内）→ 接着轮；在 t − 61（窗外）→ 从 0 起。
        #expect(ActionConstants.Cooldown.variantLookbackDays == 60)
        let walk = S.with([.stepsDrift])
        #expect(S.decide(walk, issued: [S.issued(.walk, on: S.t - 60, variant: 0)]).variant == 1)
        #expect(S.decide(walk, issued: [S.issued(.walk, on: S.t - 61, variant: 0)]).variant == 0)
        // 别的动作、巩固句都不影响 A 的轮换；只看 A 最近的一次。
        let others = [
            S.issued(.walk, on: S.t - 20, variant: 0),
            S.issued(.walk, on: S.t - 10, variant: 1),
            S.issued(.bedtime, on: S.t - 5, variant: 1),
            S.issued(.hold, on: S.t - 4, variant: 1, after: .walk),
        ]
        #expect(S.decide(walk, issued: others).variant == 0)

        // E 巩固句按 (E, 被巩固的动作) 各自轮换：C 之后的上一句是 variant 0 → 这次 1；A 之后的上一句 variant 1 → 这次 0。
        let consolidationHistory = [
            S.issued(.hold, on: S.t - 30, variant: 0, after: .extraSleep),
            S.issued(.hold, on: S.t - 10, variant: 1, after: .walk),
        ]
        let afterC = consolidation(after: .extraSleep, source: .sleepDebt, issued: consolidationHistory)
        #expect(afterC.consolidatedAfter == .extraSleep && afterC.variant == 1)
        #expect(afterC.text(.zhHans) == ActionCopy.consolidation(after: .extraSleep, variant: 1, language: .zhHans))
        let afterA = consolidation(after: .walk, source: .behaviorAge, issued: consolidationHistory)
        #expect(afterA.consolidatedAfter == .walk && afterA.variant == 0)
        #expect(afterA.text(.zhHans) == ActionCopy.consolidation(after: .walk, variant: 0, language: .zhHans))
        #expect(afterA.text(.zhHans) != afterC.text(.zhHans))
    }

    @Test("E 巩固句：昨日 C 已采纳且今天 sleepDebt 不成立 → C 的巩固句；昨日未采纳、来源仍成立或今天急性 → 空行")
    func consolidationSentence() {
        // 好转日（R-A17）：昨天投放了 C、已采纳，今天 C 的来源判得出且不成立、非急性。
        let good = consolidation(after: .extraSleep, source: .sleepDebt)
        #expect(good.action == .hold && good.chosenSource == nil && good.consolidatedAfter == .extraSleep)
        #expect(good.text(.zhHans) == "昨晚睡够了，今天照旧" && good.variant == 0 && good.parameters == .none)
        #expect(good.morning == SubtitleWindow(from: S.at(S.t, 8), until: S.at(S.t, 20)))
        #expect(good.evening == nil && good.subtitleKind == .consolidation)
        #expect(good.issued == IssuedAction(dayIndex: S.t, action: .hold, variant: 0, consolidatedAfter: .extraSleep))
        // 其余被巩固的动作按各自的句子。
        // A 用触发 2 的来源：步数漂移在发现后 7 天内一直成立，第二天不可能是好转日。
        for (action, source) in [(ActionID.walk, TriggerSource.behaviorAge), (.bedtime, .lateOnset), (.easyDay, .hrvBelowBand)] {
            let decision = consolidation(after: action, source: source)
            #expect(decision.consolidatedAfter == action && decision.text(.zhHans) == ActionCopy.consolidation(after: action, variant: 0, language: .zhHans))
        }

        // 昨天未采纳 / 不可判 / 没给采纳 → 空行。
        for outcome in [AdoptionOutcome.notAdopted, .unassessable] {
            #expect(consolidation(after: .extraSleep, source: .sleepDebt, adoption: outcome).text(.zhHans) == nil)
        }
        #expect(consolidation(after: .extraSleep, source: .sleepDebt, adoption: nil).text(.zhHans) == nil)

        // 来源仍成立（C 被连续冷却挡下）→ 空行。
        let yesterday = S.decide(S.with([.sleepDebt], through: S.t - 1))
        let stillDebt = S.decide(
            S.with([.sleepDebt]),
            issued: [S.issued(.extraSleep, on: S.t - 2), S.issued(.extraSleep, on: S.t - 1)],
            yesterday: yesterday, adoption: .adopted
        )
        #expect(stillDebt.action == .hold && stillDebt.text(.zhHans) == nil && stillDebt.consolidatedAfter == nil)

        // 今天急性（黄）→ 空行（急性日 E 恒空行，R-A4）。
        let acute = S.decide(S.with([.acute]), issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted)
        #expect(acute.action == .hold && acute.text(.zhHans) == nil)

        // 今天判不出 C 的来源（sleepNeeded 缺）→ 不算好转（「不成立」= 判得出且不成立）。
        let unknown = S.decide(
            S.quiet { index, draft in if index == S.t { draft.need = nil } },
            issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted
        )
        #expect(unknown.evaluation.notEvaluable.contains(.sleepDebt) && unknown.text(.zhHans) == nil)

        // 昨天的决定没投放（A 13:00 决定、无时窗）→ 没有可巩固的。
        let lateWalk = S.decide(S.with([.stepsDrift], through: S.t - 1), decidedAt: S.at(S.t - 1, 13))
        #expect(lateWalk.action == .walk && !lateWalk.isIssued)
        #expect(S.decide(S.quiet(), yesterday: lateWalk, adoption: .adopted).text(.zhHans) == nil)

        // 「昨天」必须是 t − 1：给的是 t − 2 的决定 → 空行。
        let twoDaysAgo = S.decide(S.with([.sleepDebt], through: S.t - 2))
        #expect(S.decide(S.quiet(), yesterday: twoDaysAgo, adoption: .adopted).text(.zhHans) == nil)

        // 昨天是 E（巩固句或空行）→ 不巩固 E。
        #expect(S.decide(S.quiet(), yesterday: good.withDayIndexShifted(to: S.t - 1), adoption: .adopted).text(.zhHans) == nil)
    }

    /// 一个模板代入参数后的渲染（两种语言各一条）与代入的参数串。
    private struct Rendered {
        let key: String
        let action: ActionID
        let language: CopyLanguage
        let text: String
        let parameter: String?
    }

    /// 全部模板 × 参数极值（N 15…45 每 5、X 00:00–23:30 每格、M 30…90 每 10）× 两种语言；巩固句按被巩固的动作。
    private static func renderedCatalog() -> [Rendered] {
        var rendered: [Rendered] = []
        for language in CopyLanguage.allCases {
            for variant in 0..<ActionLibrary.entry(.walk).templates.count {
                for minutes in stride(from: 15, through: 45, by: 5) {
                    let text = ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: minutes), variant: variant, language: language)
                    rendered.append(Rendered(key: "A.\(variant)", action: .walk, language: language, text: text ?? "", parameter: String(minutes)))
                }
            }
            for variant in 0..<ActionLibrary.entry(.bedtime).templates.count {
                for minute in stride(from: 0, to: 1_440, by: 30) {
                    let text = ActionCopy.render(
                        .bedtime, parameters: ActionParameters(bedtimeMinuteOfDay: minute), variant: variant, language: language
                    )
                    rendered.append(Rendered(
                        key: "B.\(variant)", action: .bedtime, language: language, text: text ?? "",
                        parameter: ClockText.text(minuteOfDay: minute, language: language)
                    ))
                }
            }
            for variant in 0..<ActionLibrary.entry(.extraSleep).templates.count {
                for minutes in stride(from: 30, through: 90, by: 10) {
                    let text = ActionCopy.render(
                        .extraSleep, parameters: ActionParameters(extraSleepMinutes: minutes), variant: variant, language: language
                    )
                    rendered.append(Rendered(key: "C.\(variant)", action: .extraSleep, language: language, text: text ?? "", parameter: String(minutes)))
                }
            }
            for action in [ActionID.easyDay, .weeklyAerobic] {
                for variant in 0..<ActionLibrary.entry(action).templates.count {
                    let text = ActionCopy.render(action, parameters: .none, variant: variant, language: language)
                    rendered.append(Rendered(key: "\(action.rawValue).\(variant)", action: action, language: language, text: text ?? "", parameter: nil))
                }
            }
            for action in ActionID.allCases {
                for variant in 0..<(ActionLibrary.consolidation[action]?.count ?? 0) {
                    let text = ActionCopy.consolidation(after: action, variant: variant, language: language)
                    rendered.append(Rendered(key: "E.\(action.rawValue).\(variant)", action: .hold, language: language, text: text, parameter: nil))
                }
            }
        }
        return rendered
    }

    @Test("文案：两种语言 × 全部模板 × 参数极值——长度不超预算、无禁用词（三张表）、除参数外无数字、无感叹号、字幕行不加句号")
    func copyConstraints() {
        let rendered = Self.renderedCatalog()
        #expect(rendered.count == 2 * (14 + 96 + 14 + 4 + 8))
        #expect(ActionConstants.Copy.budget(.walk) == .subtitleSmall && ActionConstants.Copy.budget(.weeklyAerobic) == .subtitleMedium)
        #expect(CopyBudget.subtitleSmall.limit(.zhHans) == 12 && CopyBudget.subtitleSmall.limit(.en) == 22)
        for item in rendered {
            #expect(!item.text.isEmpty, "\(item.key)")
            let budget = ActionConstants.Copy.budget(item.action)
            #expect(budget.fits(item.text, item.language), "\(item.key) \(item.language.rawValue): \(item.text)")
            #expect(CopyRules.forbiddenHits(in: item.text, language: item.language, lists: CopyRules.allLists).isEmpty, "\(item.text)")
            // 参数原样出现一次；去掉参数后不剩任何数字。
            let stripped = item.parameter.map { item.text.replacingOccurrences(of: $0, with: "") } ?? item.text
            if let parameter = item.parameter { #expect(item.text.components(separatedBy: parameter).count == 2, "\(item.text)") }
            #expect(!stripped.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }, "\(item.text)")
            #expect(!item.text.contains("!") && !item.text.contains("！"), "\(item.text)")
            if item.language == .en, item.action != .weeklyAerobic {
                #expect(!item.text.hasSuffix("."), "字幕行不加句号：\(item.text)")
                #expect(item.text.first?.isUppercase == true, "句首大写：\(item.text)")
            }
        }

        // 缺参数不渲染；E 空行没有文案；variant 越界按模数取（两种语言一样）。
        for language in CopyLanguage.allCases {
            #expect(ActionCopy.render(.walk, parameters: .none, variant: 0, language: language) == nil)
            #expect(ActionCopy.render(.bedtime, parameters: ActionParameters(walkMinutes: 20), variant: 0, language: language) == nil)
            #expect(ActionCopy.render(.extraSleep, parameters: .none, variant: 0, language: language) == nil)
            #expect(ActionCopy.render(.hold, parameters: .none, variant: 0, language: language) == nil)
            #expect(
                ActionCopy.render(.easyDay, parameters: .none, variant: 2, language: language)
                    == ActionCopy.render(.easyDay, parameters: .none, variant: 0, language: language)
            )
            #expect(
                ActionCopy.render(.easyDay, parameters: .none, variant: -1, language: language)
                    == ActionCopy.render(.easyDay, parameters: .none, variant: 1, language: language)
            )
            #expect(ActionCopy.consolidation(after: .hold, variant: 0, language: language).isEmpty)
            #expect(ActionCopy.consolidation(after: .weeklyAerobic, variant: 0, language: language).isEmpty)
        }
        // 模板就在 ActionConstants.Copy（动作库引用它）。
        for action in ActionID.allCases {
            #expect(ActionLibrary.entry(action).templates == ActionConstants.Copy.templates(action))
        }
        #expect(ActionLibrary.consolidation == ActionConstants.Copy.consolidation)
    }

    @Test("示例两种语言都出得来：「今天走 25 分钟」/ Walk 25 min today、「今晚 23:00 前躺下」/ In bed by 11 PM……")
    func specExamples() {
        #expect(ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: 25), variant: 0, language: .zhHans) == "今天走 25 分钟")
        #expect(ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: 25), variant: 0, language: .en) == "Walk 25 min today")
        #expect(ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: 25), variant: 1, language: .zhHans) == "出门走 25 分钟")
        #expect(ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: 25), variant: 1, language: .en) == "Take a 25-min walk")
        #expect(ActionCopy.render(.bedtime, parameters: ActionParameters(bedtimeMinuteOfDay: 23 * 60), variant: 0, language: .zhHans) == "今晚 23:00 前躺下")
        #expect(ActionCopy.render(.bedtime, parameters: ActionParameters(bedtimeMinuteOfDay: 23 * 60), variant: 0, language: .en) == "In bed by 11 PM")
        #expect(ActionCopy.render(.bedtime, parameters: ActionParameters(bedtimeMinuteOfDay: 22 * 60 + 30), variant: 1, language: .en) == "Get to bed by 10:30 PM")
        // C（actions-v2，阶段 7 Task 27）：提前上床；actions-v1 的旧决定按旧模板重渲染。
        #expect(ActionCopy.render(.extraSleep, parameters: ActionParameters(extraSleepMinutes: 40), variant: 0, language: .zhHans) == "今晚提前 40 分钟上床")
        #expect(ActionCopy.render(.extraSleep, parameters: ActionParameters(extraSleepMinutes: 40), variant: 0, language: .en) == "To bed 40 min earlier")
        let legacy = ActionLine.action(.extraSleep, variant: 0, parameters: ActionParameters(extraSleepMinutes: 40))
        #expect(ActionCopy.text(legacy, language: .zhHans, library: ActionEngine.legacyLibraryTagV1) == "今晚多睡 40 分钟")
        #expect(ActionCopy.text(legacy, language: .en, library: ActionEngine.legacyLibraryTagV1) == "Sleep 40 min more")
        #expect(ActionCopy.render(.easyDay, parameters: .none, variant: 0, language: .zhHans) == "今天轻松点")
        #expect(ActionCopy.render(.easyDay, parameters: .none, variant: 0, language: .en) == "Take it easy today")
        #expect(ActionCopy.consolidation(after: .extraSleep, variant: 0, language: .zhHans) == "昨晚睡够了，今天照旧")
        #expect(ActionCopy.consolidation(after: .extraSleep, variant: 0, language: .en) == "Slept enough. Carry on")
    }

    @Test("目录：两种语言齐全、占位符配对（缺一种或占位符没翻过去都算缺翻译）")
    func catalogIsComplete() {
        let catalog = ActionCopy.catalog
        #expect(catalog.count == 10 + 8 + 2, "另有 actions-v1 的 C 两句（旧决定重渲染用）")
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
    }

    #if canImport(CoreText)
    @Test("宽度（裁定 R-P5-A1）：字幕行上的每个模板（最坏参数、两种语言）在字幕字体下不宽于 12 个汉字")
    func subtitleWidth() throws {
        let reference = try #require(SubtitleWidth.width(of: String(repeating: "今", count: CopyBudget.subtitleSmall.limit(.zhHans))))
        #expect(reference > 100 && reference < 160, "SF Pro Bold 11 pt 下 12 个汉字约 131 pt：\(reference)")
        for item in Self.renderedCatalog() where ActionConstants.Copy.budget(item.action) == .subtitleSmall {
            let width = try #require(SubtitleWidth.width(of: item.text))
            #expect(width <= reference + SubtitleWidth.slack, "\(item.text)：\(width) pt > \(reference) pt")
        }
    }
    #endif

    // MARK: - 夹具

    /// 昨天（t − 1）投放了 `action`（由 `source` 触发、08:00 决定），今天（接在同一段历史后面）安静；`adoption` 是昨天那条的采纳。
    private func consolidation(
        after action: ActionID, source: TriggerSource, adoption: AdoptionOutcome? = .adopted, issued: [IssuedAction] = []
    ) -> DailyActionDecision {
        let history = S.with([source], through: S.t - 1)
        let yesterday = S.decide(history, issued: issued)
        #expect(yesterday.action == action && yesterday.isIssued)
        return S.decide(
            history + S.quiet(from: S.t, through: S.t), issued: issued + [yesterday].compactMap(\.issued),
            yesterday: yesterday, adoption: adoption
        )
    }
}

extension DailyActionDecision {
    /// 同一条决定挪到另一个下标（只给「昨天是 E」的夹具用）。
    func withDayIndexShifted(to dayIndex: Int) -> DailyActionDecision {
        DailyActionDecision(
            cycleID: cycleID, dayIndex: dayIndex, decidedAt: decidedAt, action: action, chosenSource: chosenSource,
            parameters: parameters, variant: variant, consolidatedAfter: consolidatedAfter, legacyText: legacyText, morning: morning,
            evening: evening, evaluation: evaluation, blocked: blocked, deviceInconsistent: deviceInconsistent,
            engineVersion: engineVersion, libraryTag: libraryTag, supersedesDecidedAt: supersedesDecidedAt,
            maskedBySystemState: maskedBySystemState
        )
    }
}
