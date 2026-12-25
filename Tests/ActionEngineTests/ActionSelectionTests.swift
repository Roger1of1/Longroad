import AgeEngine
import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("日选择：映射、优先级、急性限制、TRAVEL、设备不一致、确定性（规格 8.1、8.3；R-A2、R-A4、R-A15、R-A16）")
struct ActionSelectionTests {

    @Test("单源：每个源给出对应动作、参数与文案")
    func singleSource() {
        // 安静日：没有源，E 空行（没有文案、没有时窗、不算投放）。
        let quiet = S.decide(S.quiet())
        #expect(quiet.evaluation.sources.isEmpty && quiet.evaluation.notEvaluable.isEmpty)
        #expect(quiet.action == .hold && quiet.chosenSource == nil && quiet.text(.zhHans) == nil)
        #expect(quiet.morning == nil && quiet.evening == nil && !quiet.isIssued && quiet.issued == nil)
        #expect(quiet.parameters == .none && quiet.blocked.isEmpty && quiet.consolidatedAfter == nil && quiet.variant == 0)
        #expect(quiet.engineVersion == ActionEngine.version && quiet.libraryTag == ActionEngine.libraryTag)
        #expect(quiet.supersedesDecidedAt == nil && quiet.cycleID == "cycle-100" && quiet.dayIndex == S.t)

        // (源, 动作, 参数, 首句文案)。典型步数 8,000 已达标 → N = 15；X = 02:45 − 3 h 30 min + 30 min = 23:45，并列取早 → 23:30。
        let table: [(TriggerSource, ActionID, ActionParameters, String)] = [
            (.stepsDrift, .walk, ActionParameters(walkMinutes: 15), "今天走 15 分钟，够了"),
            (.behaviorAge, .walk, ActionParameters(walkMinutes: 15), "今天走 15 分钟，够了"),
            (.microlifeDip, .walk, ActionParameters(walkMinutes: 15), "今天走 15 分钟，够了"),
            (.lateOnset, .bedtime, ActionParameters(bedtimeMinuteOfDay: 23 * 60 + 30), "今晚 23:30 前躺下"),
            (.sleepDebt, .extraSleep, Self.extraSleepParameters(minutes: 50), "今晚提前 50 分钟上床"),
            (.hrvBelowBand, .easyDay, .none, "今天别上强度"),
            (.hrvDailyDrop, .easyDay, .none, "今天别上强度"),
            (.consecutiveHardDays, .easyDay, .none, "今天别上强度"),
        ]
        #expect(table.map(\.0) == TriggerSource.allCases.filter { $0.action != nil && !$0.isWeekly })
        for (source, action, parameters, text) in table {
            let decision = S.decide(S.with([source]))
            #expect(decision.evaluation.sources == [source], "\(source)")
            #expect(decision.action == action && decision.chosenSource == source, "\(source)")
            #expect(decision.parameters == parameters, "\(source)")
            #expect(decision.text(.zhHans) == text && decision.variant == 0, "\(source)")
            #expect(decision.blocked.isEmpty && decision.consolidatedAfter == nil, "\(source)")
            #expect(decision.isIssued && decision.issued == IssuedAction(dayIndex: S.t, action: action, variant: 0, consolidatedAfter: nil))
        }
        // 参数与参数计算器同一个数（选择器不另算）。
        let walk = S.with([.stepsDrift])
        if let today = walk.last {
            let expected = ActionParameterCalculator.walkMinutes(
                today: today, history: Array(walk.dropLast()), ageYears: 40, scoredNights: 200
            )
            #expect(S.decide(walk).parameters.walkMinutes == expected)
        }
        // 打分夜 < 90：N = 25（R-A7）。
        let early = S.decide(S.with([.stepsDrift]), context: F.context(scoredNights: 89))
        #expect(early.parameters.walkMinutes == 25 && early.text(.zhHans) == "今天走 25 分钟，够了")
    }

    /// C 的参数（阶段 7 Task 27）：M 与钟点（60 日环形中位入睡 − M，与参数计算器同一个数）。
    private static func extraSleepParameters(minutes m: Int) -> ActionParameters {
        let days = S.with([.sleepDebt])
        let clock = days.last.flatMap { ActionParameterCalculator.extraSleepBedtime(today: $0, history: Array(days.dropLast()), minutes: m) }
        return ActionParameters(extraSleepMinutes: m, extraSleepBedtimeMinuteOfDay: clock)
    }

    @Test("优先级：D、A、B、C 四源同日成立取 D，其余记 lowerPriority")
    func priority() {
        #expect(ActionConstants.Priority.order == [.easyDay, .walk, .bedtime, .extraSleep])

        let all = S.decide(S.with([.hrvBelowBand, .stepsDrift, .lateOnset, .sleepDebt]))
        #expect(all.action == .easyDay && all.chosenSource == .hrvBelowBand)
        #expect(all.blocked == [
            BlockedCandidate(action: .walk, source: .stepsDrift, reason: .lowerPriority),
            BlockedCandidate(action: .bedtime, source: .lateOnset, reason: .lowerPriority),
            BlockedCandidate(action: .extraSleep, source: .sleepDebt, reason: .lowerPriority),
        ])

        // 逐级去掉最高的：A > B > C。
        let noD = S.decide(S.with([.stepsDrift, .lateOnset, .sleepDebt]))
        #expect(noD.action == .walk && noD.blocked.map(\.action) == [.bedtime, .extraSleep])
        let noA = S.decide(S.with([.lateOnset, .sleepDebt]))
        #expect(noA.action == .bedtime && noA.blocked == [BlockedCandidate(action: .extraSleep, source: .sleepDebt, reason: .lowerPriority)])

        // 一条动作多个源：记 allCases 序的第一个源，只记一次。
        let multi = S.decide(S.with([.consecutiveHardDays, .hrvDailyDrop, .hrvBelowBand, .behaviorAge, .microlifeDip, .stepsDrift]))
        #expect(multi.action == .easyDay && multi.chosenSource == .hrvBelowBand)
        #expect(multi.blocked == [BlockedCandidate(action: .walk, source: .stepsDrift, reason: .lowerPriority)])

        // 冷启动未开放不是「优先级低」：第 41 天 A/B/C 记 coldStart，D 照出；HRV 夜 18 时 D 记 coldStart，E 空行。
        let coldAll = S.decide(
            S.with([.hrvBelowBand, .stepsDrift, .lateOnset, .sleepDebt]), context: F.context(daysSinceFirstScored: 41)
        )
        #expect(coldAll.action == .easyDay)
        #expect(coldAll.blocked.map(\.reason) == [.coldStart, .coldStart, .coldStart])
        let coldD = S.decide(S.with([.hrvBelowBand]), context: F.context(daysSinceFirstScored: 41, hrvNights: 18))
        #expect(coldD.action == .hold && coldD.text(.zhHans) == nil)
        #expect(coldD.blocked == [BlockedCandidate(action: .easyDay, source: .hrvBelowBand, reason: .coldStart)])
    }

    @Test("急性激活：A/B/C 被挡；D 自身来源成立 → D；只有急性 → E 空行")
    func acuteRestriction() {
        // A、B、C 的源都在、今夜急性黄：三条都记 acuteRestriction，E 空行（R-A4：急性日字幕留空）。
        let blocked = S.decide(S.with([.acute, .stepsDrift, .lateOnset, .sleepDebt]))
        #expect(blocked.evaluation.acuteActive)
        #expect(blocked.action == .hold && blocked.text(.zhHans) == nil && !blocked.isIssued)
        #expect(blocked.blocked == [
            BlockedCandidate(action: .walk, source: .stepsDrift, reason: .acuteRestriction),
            BlockedCandidate(action: .bedtime, source: .lateOnset, reason: .acuteRestriction),
            BlockedCandidate(action: .extraSleep, source: .sleepDebt, reason: .acuteRestriction),
        ])

        // D 自己的非急性来源成立 → D（A/B/C 仍记急性，不是「优先级低」）。
        let easy = S.decide(S.with([.acute, .hrvBelowBand, .stepsDrift, .sleepDebt]))
        #expect(easy.action == .easyDay && easy.chosenSource == .hrvBelowBand && easy.text(.zhHans) == "今天别上强度")
        #expect(easy.blocked.map(\.reason) == [.acuteRestriction, .acuteRestriction])

        // 只有急性：E 空行，没有被挡的候选（急性本身不映射动作）。
        let only = S.decide(S.with([.acute]))
        #expect(only.evaluation.sources == [.acute])
        #expect(only.action == .hold && only.text(.zhHans) == nil && only.blocked.isEmpty && only.morning == nil)

        // 急性 = 近 7 天内未被 R3 撤销的红（R-A16）：红在 t − 6 仍挡 A；红在 t − 7 不挡；红被 R3 改标后不挡。
        func withRed(at day: Int, revised: Set<Int> = []) -> DailyActionDecision {
            let days = S.with([.stepsDrift]) { index, draft in
                if index == day { draft.engine = F.engine(red: true) }
            }
            return S.decide(days, context: F.context(revised: revised))
        }
        #expect(withRed(at: S.t - 6).action == .hold)
        #expect(withRed(at: S.t - 6).blocked == [BlockedCandidate(action: .walk, source: .stepsDrift, reason: .acuteRestriction)])
        #expect(withRed(at: S.t - 7).action == .walk)
        #expect(withRed(at: S.t - 6, revised: [S.t - 6]).action == .walk)
    }

    /// The scene Home says "Very low recovery" on the morning of the lowest tier and the day's sentence beside it (D-UI-25): the advice
    /// must not send the person out for a walk then, whatever else would ask for one.
    @Test("A morning of the lowest tier never asks for a walk, whichever sources hold with it")
    func veryLowMorningIsNoWalk() {
        let others: [TriggerSource] = TriggerSource.allCases.filter { $0 != .acute && !$0.isWeekly }
        var walks = 0
        for mask in 0..<(1 << others.count) {
            let sources: Set<TriggerSource> = Set(others.indices.filter { mask & (1 << $0) != 0 }.map { others[$0] })
            let band: BandPosition = sources.contains(.hrvBelowBand) ? .below : .within
            let yellow: DailyActionDecision = S.decide(S.with(sources.union([.acute])))
            let red: DailyActionDecision = S.decide(S.with(sources) { index, draft in
                guard index == S.t else { return }
                draft.engine = F.engine(
                    red: true, band: band, kiviniemi: sources.contains(.hrvDailyDrop),
                    deviation: sources.contains(.hrvDailyDrop) ? -0.3 : 0.02, stepsDecline: sources.contains(.stepsDrift)
                )
            })
            for (isYellow, decision) in [(true, yellow), (false, red)] {
                let tier: StatusTier? = StatusItem.tier(
                    band: band, acuteIsYellow: isYellow, cusumIsRed: !isYellow, labels: [], isScored: true
                )
                #expect(tier == .recover && decision.evaluation.acuteActive, "\(sources)")
                #expect(decision.action == .easyDay || decision.action == .hold, "\(sources): \(decision.action)")
            }
            // The same day without the acute night: some of them would have been walks.
            if S.decide(S.with(sources)).action == .walk { walks += 1 }
        }
        #expect(walks > 0, "the sources here can ask for a walk")
    }

    @Test("TRAVEL：C 不出，B 照常且 X 为目的地钟点")
    func travel() {
        // 最后三夜在洛杉矶（−07:00），按当地钟点 00:30 入睡；今天欠觉 50 分钟。
        let losAngeles: TimeInterval = -7 * 3_600
        let days = S.quiet { index, draft in
            guard index >= S.t - 2 else { return }
            draft.labels = [.travel]
            draft.offset = losAngeles
            draft.onset = 30
            if index == S.t {
                draft.tst = F.duration(hours: 6, minutes: 40)
                draft.need = F.duration(hours: 7, minutes: 30)
            }
        }
        let decision = S.decide(days)
        // 欠觉照算但 TRAVEL 不给 C（规格 8.1 禁忌）：C 连候选都不是。
        #expect(isApproximatelyEqual(decision.evaluation.quantities.sleepDebtMinutes, 50))
        #expect(!decision.evaluation.sources.contains(.sleepDebt))
        #expect(!decision.blocked.contains { $0.action == .extraSleep })
        // 入睡按目的地钟点比（洛杉矶 00:30 对中位 23:00，晚 90 分钟）；按居住地钟点那是 15:30，根本不晚。
        #expect(isApproximatelyEqual(decision.evaluation.quantities.onsetDeviationMinutes, 90))
        #expect(decision.action == .bedtime && decision.chosenSource == .lateOnset)
        // X 是当地钟点：中点中位 02:45（洛杉矶的三夜 04:15 不改中位）、TST 中位 7 h → 23:45 → 并列取早 23:30。
        #expect(decision.parameters == ActionParameters(bedtimeMinuteOfDay: 23 * 60 + 30))
        #expect(decision.text(.zhHans) == "今晚 23:30 前躺下")
    }

    @Test("设备不一致：选择逐位不变，只多一位标记")
    func deviceInconsistent() throws {
        // R-A15：放开急性限制就是在 RHR 读数不可信时放出走路类动作——方向不对；所以选择一位不动。
        let scenarios: [(days: [ActionDay], issued: [IssuedAction])] = [
            (S.quiet(), []),
            (S.with([.acute, .stepsDrift, .sleepDebt]), []),
            (S.with([.hrvBelowBand, .lateOnset]), [S.issued(.easyDay, on: S.t - 1), S.issued(.easyDay, on: S.t - 2)]),
            (S.with([.sleepDebt]), [S.issued(.extraSleep, on: S.t - 3, variant: 0)]),
        ]
        for scenario in scenarios {
            let plain = S.decide(scenario.days, issued: scenario.issued)
            let flagged = S.decide(scenario.days, issued: scenario.issued, deviceInconsistent: true)
            #expect(!plain.deviceInconsistent && flagged.deviceInconsistent)
            let plainJSON = String(decoding: try S.canonicalJSON(plain), as: UTF8.self)
            let flaggedJSON = String(decoding: try S.canonicalJSON(flagged), as: UTF8.self)
            #expect(plainJSON.contains(#""deviceInconsistent":false"#))
            #expect(flaggedJSON.replacingOccurrences(of: #""deviceInconsistent":true"#, with: #""deviceInconsistent":false"#) == plainJSON)
        }
    }

    @Test("确定性：同一输入两次逐位相同；history 与 issued 乱序给入结果不变")
    func determinism() throws {
        let days = S.with([.hrvBelowBand, .stepsDrift, .lateOnset, .sleepDebt])
        let issued = [
            S.issued(.easyDay, on: S.t - 1, variant: 1),
            S.issued(.easyDay, on: S.t - 2, variant: 0),
            S.issued(.walk, on: S.t - 4, variant: 1),
            S.issued(.bedtime, on: S.t - 9, variant: 0),
            S.issued(.hold, on: S.t - 12, variant: 1, after: .extraSleep),
        ]
        let first = S.decide(days, issued: issued)
        let second = S.decide(days, issued: issued)
        #expect(first == second)
        #expect(try S.canonicalJSON(first) == S.canonicalJSON(second))
        // D 连续两天已投放 → 挡；A 最近一次 variant 1 → 这次 0。
        #expect(first.action == .walk && first.variant == 0)
        #expect(first.blocked.first == BlockedCandidate(action: .easyDay, source: .hrvBelowBand, reason: .cooldownConsecutive))

        // 乱序：历史倒序、交错；投放记录倒序、轮转。结果逐位不变。
        guard let today = days.last else { return }
        let history = Array(days.dropLast())
        let interleaved = history.enumerated().sorted { ($0.offset % 3, -$0.offset) < ($1.offset % 3, -$1.offset) }.map(\.element)
        for (shuffledHistory, shuffledIssued) in [
            (Array(history.reversed()), Array(issued.reversed())),
            (interleaved, Array(issued[2...] + issued[..<2])),
        ] {
            let inputs = DayDecisionInputs(
                today: today, history: shuffledHistory, issued: shuffledIssued, yesterdayDecision: nil, yesterdayAdoption: nil,
                context: F.context(), deviceInconsistent: false, decidedAt: S.at(S.t, 8), calendar: S.calendar
            )
            let shuffled = ActionSelector.decideDay(inputs)
            #expect(shuffled == first)
            #expect(try S.canonicalJSON(shuffled) == S.canonicalJSON(first))
        }
    }
}
