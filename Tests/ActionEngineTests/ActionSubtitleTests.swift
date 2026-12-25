import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("字幕时窗与字幕行（规格 8.3 可接受性门控、10.6；R-A11）")
struct ActionSubtitleTests {

    @Test("时窗：A/D/E 早窗 [决定, 20:00)；12:00 后决定无早窗")
    func morningOnlyWindows() {
        typealias C = ActionConstants.Subtitle
        #expect(C.morningCutoffHour == 12 && C.eveningHour == 20 && C.overnightClearHour == 4)

        for source in [TriggerSource.stepsDrift, .hrvBelowBand] {
            let decided = S.at(S.t, 7, 30)
            let decision = S.decide(S.with([source]), decidedAt: decided)
            #expect(decision.morning == SubtitleWindow(from: decided, until: S.at(S.t, 20)), "\(source)")
            #expect(decision.evening == nil && decision.isIssued && decision.subtitleKind == .action, "\(source)")
            // 11:59 仍有早窗；恰 12:00 与之后都没有（「结算后至当日 12:00」）。
            #expect(S.decide(S.with([source]), decidedAt: S.at(S.t, 11, 59)).morning?.from == S.at(S.t, 11, 59))
            for late in [S.at(S.t, 12), S.at(S.t, 15), S.at(S.t, 21)] {
                let decision = S.decide(S.with([source]), decidedAt: late)
                #expect(decision.morning == nil && decision.evening == nil && !decision.isIssued && decision.text(.zhHans) != nil)
                #expect(decision.subtitleKind == nil)
            }
        }
        // E 巩固句同 A / D；E 空行没有时窗。
        let history = S.with([.sleepDebt], through: S.t - 1)
        let yesterday = S.decide(history)
        let today = history + S.quiet(from: S.t, through: S.t)
        let early = S.decide(today, issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted)
        #expect(early.morning == SubtitleWindow(from: S.at(S.t, 8), until: S.at(S.t, 20)))
        #expect(early.evening == nil)
        let afternoon = S.decide(
            today, issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted, decidedAt: S.at(S.t, 13)
        )
        #expect(afternoon.consolidatedAfter == .extraSleep && afternoon.morning == nil && !afternoon.isIssued)
        let blank = S.decide(S.quiet())
        #expect(blank.morning == nil && blank.evening == nil && blank.subtitleKind == nil)
    }

    @Test("时窗：B/C 早窗 + 晚窗 [20:00, 次日 04:00)；13:00 决定只有晚窗；20:30 决定晚窗从 20:30 起")
    func eveningWindows() throws {
        for source in [TriggerSource.lateOnset, .sleepDebt] {
            let days = S.with([source])
            let morning = S.decide(days, decidedAt: S.at(S.t, 8))
            #expect(morning.text(.zhHans) != nil && morning.line != nil, "时窗不带文字，文字由决定的一行按语言渲染")
            #expect(morning.morning == SubtitleWindow(from: S.at(S.t, 8), until: S.at(S.t, 20)))
            #expect(morning.evening == SubtitleWindow(from: S.at(S.t, 20), until: S.at(S.t, 28)))

            // 13:00：过了 12:00 的门限，只有晚窗（晚间动作的时段本来就在 20:00，不受门限）。
            let afternoon = S.decide(days, decidedAt: S.at(S.t, 13))
            #expect(afternoon.morning == nil && afternoon.isIssued)
            #expect(afternoon.evening == SubtitleWindow(from: S.at(S.t, 20), until: S.at(S.t, 28)))

            // 20:30：晚窗从决定起；23:59 同理。
            #expect(S.decide(days, decidedAt: S.at(S.t, 20, 30)).evening?.from == S.at(S.t, 20, 30))
            let nearMidnight = S.decide(days, decidedAt: S.at(S.t, 23, 59))
            #expect(nearMidnight.evening == SubtitleWindow(from: S.at(S.t, 23, 59), until: S.at(S.t, 28)))
        }

        // 当地钟点（跨夏令时）：洛杉矶 2026-03-08 这天只有 23 小时；20:00 与次日 04:00 按当地钟点，不是「零点 + 20 h」。
        var losAngeles = Calendar(identifier: .gregorian)
        losAngeles.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        func local(_ day: Int, _ hour: Int) throws -> Date {
            try #require(losAngeles.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour)))
        }
        let decided = try local(8, 8)
        let evening = try local(8, 20)
        let clear = try local(9, 4)
        let decision = ActionSelector.decideDay(S.inputs(S.with([.lateOnset]), decidedAt: decided, calendar: losAngeles))
        #expect(decision.morning?.until == evening)
        #expect(decision.evening?.from == evening && decision.evening?.until == clear)
        #expect(evening.timeIntervalSince(losAngeles.startOfDay(for: decided)) == 19 * 3_600)
    }

    @Test("字幕：A 在当日走动段累计 ≥ N 后 now 为 nil")
    func walkDelivered() throws {
        let walk = S.decide(S.with([.stepsDrift]))
        let minutes = try #require(walk.parameters.walkMinutes)
        let text = try #require(walk.text(.zhHans))
        #expect(minutes == 15)
        let midMorning = S.at(S.t, 10)
        #expect(ActionSubtitle.lines(decision: walk, at: midMorning, walkedMinutes: 0, language: .zhHans)
            == ActionLines(now: text, fromEvening: "", nowAdvice: .walk(minutes: 15)))
        #expect(ActionSubtitle.lines(decision: walk, at: midMorning, walkedMinutes: 14.9, language: .zhHans).now == text)
        #expect(ActionSubtitle.lines(decision: walk, at: midMorning, walkedMinutes: 15, language: .zhHans) == ActionLines(now: nil, fromEvening: ""))
        #expect(ActionSubtitle.lines(decision: walk, at: midMorning, walkedMinutes: 40, language: .zhHans).now == nil)
        // 进度只给 UI 画形状：min(1, walked / N)；非 A 决定为 nil。
        #expect(isApproximatelyEqual(WalkProgress.fraction(decision: walk, walkedMinutes: 6), 0.4))
        #expect(WalkProgress.fraction(decision: walk, walkedMinutes: 40) == 1)
        #expect(WalkProgress.fraction(decision: walk, walkedMinutes: 0) == 0)

        // 走动分钟与别的动作无关：D 走多少都照显示。
        let easy = S.decide(S.with([.hrvBelowBand]))
        #expect(ActionSubtitle.lines(decision: easy, at: midMorning, walkedMinutes: 60, language: .zhHans).now == "今天别上强度")
        #expect(WalkProgress.fraction(decision: easy, walkedMinutes: 60) == nil)
    }

    @Test("字幕：fromEvening 对 A/D/E 为 \"\"、对 B/C 为晚窗文本、无决定为 nil；次日 04:00 后 now 为 nil")
    func lines() throws {
        // 无决定：两行都 nil（沿用基准，不清空）。
        #expect(ActionSubtitle.lines(decision: nil, at: S.at(S.t, 10), walkedMinutes: 0, language: .zhHans) == ActionLines(now: nil, fromEvening: nil))

        // A / D / E（巩固句与空行）：20:00 起清空。
        let history = S.with([.sleepDebt], through: S.t - 1)
        let yesterday = S.decide(history)
        let consolidation = S.decide(
            history + S.quiet(from: S.t, through: S.t), issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted
        )
        #expect(consolidation.consolidatedAfter == .extraSleep)
        for decision in [S.decide(S.with([.stepsDrift])), S.decide(S.with([.hrvBelowBand])), consolidation, S.decide(S.quiet())] {
            #expect(ActionSubtitle.lines(decision: decision, at: S.at(S.t, 19, 59), walkedMinutes: 0, language: .zhHans).now == decision.text(.zhHans))
            #expect(ActionSubtitle.lines(decision: decision, at: S.at(S.t, 20), walkedMinutes: 0, language: .zhHans) == ActionLines(now: nil, fromEvening: ""))
            // 决定之前没有行。
            #expect(ActionSubtitle.lines(decision: decision, at: S.at(S.t, 7), walkedMinutes: 0, language: .zhHans).now == nil)
        }

        // B / C：早窗接晚窗，次日 04:00 清（昨晚的「前躺下」不带进今天）。
        for source in [TriggerSource.lateOnset, .sleepDebt] {
            let decision = S.decide(S.with([source]))
            let text = try #require(decision.text(.zhHans))
            #expect(ActionSubtitle.lines(decision: decision, at: S.at(S.t, 7, 59), walkedMinutes: 0, language: .zhHans)
                == ActionLines(now: nil, fromEvening: text, eveningAdvice: decision.advice))
            for at in [S.at(S.t, 8), S.at(S.t, 19, 59), S.at(S.t, 20), S.at(S.t, 27, 59)] {
                #expect(ActionSubtitle.lines(decision: decision, at: at, walkedMinutes: 0, language: .zhHans)
                    == ActionLines(now: text, fromEvening: text, nowAdvice: decision.advice, eveningAdvice: decision.advice))
            }
            #expect(ActionSubtitle.lines(decision: decision, at: S.at(S.t, 28), walkedMinutes: 0, language: .zhHans).now == nil)
            // 13:00 决定：13:00–20:00 没有行，20:00 起有。
            let afternoon = S.decide(S.with([source]), decidedAt: S.at(S.t, 13))
            #expect(ActionSubtitle.lines(decision: afternoon, at: S.at(S.t, 15), walkedMinutes: 0, language: .zhHans)
                == ActionLines(now: nil, fromEvening: text, eveningAdvice: decision.advice))
            #expect(ActionSubtitle.lines(decision: afternoon, at: S.at(S.t, 21), walkedMinutes: 0, language: .zhHans).now == text)
        }
    }

    /// D-UI-25 (25 December 2026): the Home Screen widget words the advice itself, so it has to know what is asked, not how it was
    /// worded this time.
    @Test("What a line asks for: every action's advice, the same for each of its wordings; no line, no advice")
    func adviceOfEveryLine() throws {
        let parameters = ActionParameters(walkMinutes: 25, bedtimeMinuteOfDay: 1_365, extraSleepMinutes: 40)
        let expected: [ActionID: DayAdvice] = [
            .walk: .walk(minutes: 25), .bedtime: .bedtime(minuteOfDay: 1_365), .extraSleep: .earlierNight(minutes: 40),
            .easyDay: .easyDay, .weeklyAerobic: .outdoorCardio,
        ]
        for action in ActionID.allCases {
            for variant in 0..<max(ActionCopy.variantCount(action), 1) {
                #expect(ActionLine.action(action, variant: variant, parameters: parameters).advice == expected[action], "\(action) \(variant)")
            }
            for variant in 0..<ActionCopy.consolidationCount(after: action) {
                #expect(ActionLine.consolidation(after: action, variant: variant).advice == .carryOn, "after \(action)")
            }
        }
        for action in [ActionID.walk, .bedtime, .extraSleep] {
            #expect(ActionLine.action(action, variant: 0, parameters: .none).advice == nil, "\(action) without its amount")
        }

        // Beside the words, never without them: before the window, once the walk is done, at 20:00 when the line is cleared.
        let easy = S.decide(S.with([.hrvBelowBand]))
        #expect(easy.advice == .easyDay)
        let morning = ActionSubtitle.lines(decision: easy, at: S.at(S.t, 10), walkedMinutes: 0, language: .en)
        #expect(morning.nowAdvice == .easyDay && morning.eveningAdvice == nil)
        #expect(ActionSubtitle.lines(decision: easy, at: S.at(S.t, 7), walkedMinutes: 0, language: .en).nowAdvice == nil)
        #expect(S.decide(S.quiet()).advice == nil, "an empty line asks for nothing")
        #expect(ActionLines(now: nil, fromEvening: "", nowAdvice: .easyDay, eveningAdvice: .easyDay) == ActionLines(now: nil, fromEvening: ""))
    }
}
