import Foundation
import ModelEngine
import Testing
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
            texts.append(decision.text ?? "")
        }
        #expect(texts.count == 5)
        for (earlier, later) in zip(texts, texts.dropFirst()) {
            #expect(earlier != later)
        }
        #expect(texts[0] == texts[2] && texts[1] == texts[3])
        #expect(Set(texts) == ["今天走 15 分钟，够了", "走 15 分钟就好"])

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
        #expect(afterC.text == ActionCopy.consolidation(after: .extraSleep, variant: 1))
        let afterA = consolidation(after: .walk, source: .behaviorAge, issued: consolidationHistory)
        #expect(afterA.consolidatedAfter == .walk && afterA.variant == 0)
        #expect(afterA.text == ActionCopy.consolidation(after: .walk, variant: 0))
        #expect(afterA.text != afterC.text)
    }

    @Test("E 巩固句：昨日 C 已采纳且今天 sleepDebt 不成立 → C 的巩固句；昨日未采纳、来源仍成立或今天急性 → 空行")
    func consolidationSentence() {
        // 好转日（R-A17）：昨天投放了 C、已采纳，今天 C 的来源判得出且不成立、非急性。
        let good = consolidation(after: .extraSleep, source: .sleepDebt)
        #expect(good.action == .hold && good.chosenSource == nil && good.consolidatedAfter == .extraSleep)
        #expect(good.text == "昨晚睡够了，今天照旧" && good.variant == 0 && good.parameters == .none)
        #expect(good.morning == SubtitleWindow(from: S.at(S.t, 8), until: S.at(S.t, 20), text: "昨晚睡够了，今天照旧"))
        #expect(good.evening == nil && good.subtitleKind == .consolidation)
        #expect(good.issued == IssuedAction(dayIndex: S.t, action: .hold, variant: 0, consolidatedAfter: .extraSleep))
        // 其余被巩固的动作按各自的句子。
        // A 用触发 2 的来源：步数漂移在发现后 7 天内一直成立，第二天不可能是好转日。
        for (action, source) in [(ActionID.walk, TriggerSource.behaviorAge), (.bedtime, .lateOnset), (.easyDay, .hrvBelowBand)] {
            let decision = consolidation(after: action, source: source)
            #expect(decision.consolidatedAfter == action && decision.text == ActionCopy.consolidation(after: action, variant: 0))
        }

        // 昨天未采纳 / 不可判 / 没给采纳 → 空行。
        for outcome in [AdoptionOutcome.notAdopted, .unassessable] {
            #expect(consolidation(after: .extraSleep, source: .sleepDebt, adoption: outcome).text == nil)
        }
        #expect(consolidation(after: .extraSleep, source: .sleepDebt, adoption: nil).text == nil)

        // 来源仍成立（C 被连续冷却挡下）→ 空行。
        let yesterday = S.decide(S.with([.sleepDebt], through: S.t - 1))
        let stillDebt = S.decide(
            S.with([.sleepDebt]),
            issued: [S.issued(.extraSleep, on: S.t - 2), S.issued(.extraSleep, on: S.t - 1)],
            yesterday: yesterday, adoption: .adopted
        )
        #expect(stillDebt.action == .hold && stillDebt.text == nil && stillDebt.consolidatedAfter == nil)

        // 今天急性（黄）→ 空行（急性日 E 恒空行，R-A4）。
        let acute = S.decide(S.with([.acute]), issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted)
        #expect(acute.action == .hold && acute.text == nil)

        // 今天判不出 C 的来源（sleepNeeded 缺）→ 不算好转（「不成立」= 判得出且不成立）。
        let unknown = S.decide(
            S.quiet { index, draft in if index == S.t { draft.need = nil } },
            issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted
        )
        #expect(unknown.evaluation.notEvaluable.contains(.sleepDebt) && unknown.text == nil)

        // 昨天的决定没投放（A 13:00 决定、无时窗）→ 没有可巩固的。
        let lateWalk = S.decide(S.with([.stepsDrift], through: S.t - 1), decidedAt: S.at(S.t - 1, 13))
        #expect(lateWalk.action == .walk && !lateWalk.isIssued)
        #expect(S.decide(S.quiet(), yesterday: lateWalk, adoption: .adopted).text == nil)

        // 「昨天」必须是 t − 1：给的是 t − 2 的决定 → 空行。
        let twoDaysAgo = S.decide(S.with([.sleepDebt], through: S.t - 2))
        #expect(S.decide(S.quiet(), yesterday: twoDaysAgo, adoption: .adopted).text == nil)

        // 昨天是 E（巩固句或空行）→ 不巩固 E。
        #expect(S.decide(S.quiet(), yesterday: good.withDayIndexShifted(to: S.t - 1), adoption: .adopted).text == nil)
    }

    @Test("文案：全部模板 × 参数极值（N 15/45、X 00:00–23:30 每格、M 30/90）≤ 12 字、无禁用词、除参数外无数字")
    func copyConstraints() {
        // 规格 8.5 的禁用词 + 7.4「疾病 / 风险 / 死亡」与统计术语 + 10.6「微生命」三个字。
        for word in ["应该", "必须", "风险", "死亡", "疾病", "你的年龄增加了", "微生命", "ARL", "后验", "置信序列"] {
            #expect(ActionCopy.forbiddenWords.contains(word), "\(word)")
        }
        #expect(ActionConstants.Copy.maxCharacters == 12)

        // (渲染结果, 代入的参数串)
        var rendered: [(String, String?)] = []
        for variant in 0..<ActionLibrary.entry(.walk).templates.count {
            for minutes in [15, 45] {
                let text = ActionCopy.render(.walk, parameters: ActionParameters(walkMinutes: minutes), variant: variant)
                rendered.append((text ?? "", String(minutes)))
            }
        }
        for variant in 0..<ActionLibrary.entry(.bedtime).templates.count {
            for minute in stride(from: 0, to: 1_440, by: 30) {
                let text = ActionCopy.render(.bedtime, parameters: ActionParameters(bedtimeMinuteOfDay: minute), variant: variant)
                rendered.append((text ?? "", ActionCopy.clock(minute)))
            }
        }
        for variant in 0..<ActionLibrary.entry(.extraSleep).templates.count {
            for minutes in [30, 90] {
                let text = ActionCopy.render(.extraSleep, parameters: ActionParameters(extraSleepMinutes: minutes), variant: variant)
                rendered.append((text ?? "", String(minutes)))
            }
        }
        for action in [ActionID.easyDay, .weeklyAerobic] {
            for variant in 0..<ActionLibrary.entry(action).templates.count {
                rendered.append((ActionCopy.render(action, parameters: .none, variant: variant) ?? "", nil))
            }
        }
        for (action, lines) in ActionLibrary.consolidation {
            for variant in 0..<lines.count {
                rendered.append((ActionCopy.consolidation(after: action, variant: variant), nil))
            }
        }
        #expect(rendered.count == 4 + 96 + 4 + 4 + 8)
        for (text, parameter) in rendered {
            #expect(!text.isEmpty)
            #expect(text.count <= ActionConstants.Copy.maxCharacters, "\(text)")
            #expect(!ActionCopy.forbiddenWords.contains { text.contains($0) }, "\(text)")
            // 参数原样出现一次；去掉参数后不剩任何数字。
            let stripped = parameter.map { text.replacingOccurrences(of: $0, with: "") } ?? text
            if let parameter { #expect(text.components(separatedBy: parameter).count == 2, "\(text)") }
            #expect(!stripped.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) }, "\(text)")
        }

        // 钟点：两位时、两位分，模一天。
        #expect(ActionCopy.clock(0) == "00:00" && ActionCopy.clock(30) == "00:30" && ActionCopy.clock(23 * 60 + 30) == "23:30")
        #expect(ActionCopy.clock(1_440) == "00:00" && ActionCopy.clock(-30) == "23:30" && ActionCopy.clock(9 * 60 + 5) == "09:05")
        // 缺参数不渲染；E 空行没有文案；variant 越界按模数取。
        #expect(ActionCopy.render(.walk, parameters: .none, variant: 0) == nil)
        #expect(ActionCopy.render(.bedtime, parameters: ActionParameters(walkMinutes: 20), variant: 0) == nil)
        #expect(ActionCopy.render(.extraSleep, parameters: .none, variant: 0) == nil)
        #expect(ActionCopy.render(.hold, parameters: .none, variant: 0) == nil)
        #expect(ActionCopy.render(.easyDay, parameters: .none, variant: 2) == ActionCopy.render(.easyDay, parameters: .none, variant: 0))
        #expect(ActionCopy.render(.easyDay, parameters: .none, variant: -1) == ActionCopy.render(.easyDay, parameters: .none, variant: 1))
        #expect(ActionCopy.consolidation(after: .hold, variant: 0).isEmpty && ActionCopy.consolidation(after: .weeklyAerobic, variant: 0).isEmpty)
        // 模板就在 ActionConstants.Copy（动作库引用它）。
        for action in ActionID.allCases {
            #expect(ActionLibrary.entry(action).templates == ActionConstants.Copy.templates(action))
        }
        #expect(ActionLibrary.consolidation == ActionConstants.Copy.consolidation)
    }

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
            parameters: parameters, variant: variant, consolidatedAfter: consolidatedAfter, text: text, morning: morning,
            evening: evening, evaluation: evaluation, blocked: blocked, deviceInconsistent: deviceInconsistent,
            engineVersion: engineVersion, libraryTag: libraryTag, supersedesDecidedAt: supersedesDecidedAt,
            maskedBySystemState: maskedBySystemState
        )
    }
}
