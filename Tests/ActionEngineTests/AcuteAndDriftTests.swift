import Foundation
import Testing
@testable import ActionEngine

private typealias F = ActionDayFixtures

@Suite("急性激活与步数漂移（R-A16、R-A14）")
struct AcuteAndDriftTests {

    @Test("acute：当夜黄、7 天内红算激活；第 8 天不算；红夜被 R3 改标后不算")
    func acuteActivation() {
        let t = 100
        let quiet = F.series(80...t)

        func active(_ days: [ActionDay], revised: Set<Int> = []) -> Bool {
            guard let today = days.last else { return false }
            return TriggerEvaluator.isAcuteActive(today: today, history: Array(days.dropLast()), revised: revised)
        }

        #expect(!active(quiet))
        #expect(!F.evaluate(quiet).acuteActive)

        // 当夜黄。
        let yellow = F.replacing(quiet, at: t) { $0.engine = F.engine(yellow: true) }
        #expect(active(yellow))
        let yellowEvaluation = F.evaluate(yellow)
        #expect(yellowEvaluation.acuteActive && yellowEvaluation.sources.contains(.acute))
        #expect(!yellowEvaluation.notEvaluable.contains(.acute))
        // 昨夜黄不延续（黄只算当夜）。
        #expect(!active(F.replacing(quiet, at: t - 1) { $0.engine = F.engine(yellow: true) }))

        // 红：[t − 6, t] 内算，第 8 天（t − 7）不算。
        for redDay in (t - 6)...t {
            #expect(active(F.replacing(quiet, at: redDay) { $0.engine = F.engine(red: true) }), "红在 \(redDay)")
        }
        let redEighthDay = F.replacing(quiet, at: t - 7) { $0.engine = F.engine(red: true) }
        #expect(!active(redEighthDay))
        #expect(!F.evaluate(redEighthDay).acuteActive)

        // 红夜被 R3 改标 TRANSIENT_IMMUNE：不算；同窗另有未改标的红仍算。
        let redThreeDaysAgo = F.replacing(quiet, at: t - 3) { $0.engine = F.engine(red: true) }
        #expect(active(redThreeDaysAgo))
        #expect(!active(redThreeDaysAgo, revised: [t - 3]))
        #expect(!F.evaluate(redThreeDaysAgo, context: F.context(revised: [t - 3])).acuteActive)
        let twoReds = F.replacing(redThreeDaysAgo, at: t - 1) { $0.engine = F.engine(red: true) }
        #expect(active(twoReds, revised: [t - 3]))

        // 今天没有引擎输出：黄不可评估（进 notEvaluable、不激活）；但窗内已知的红照样激活（安全方向）。
        let noEngineToday = F.replacing(quiet, at: t) { $0.engine = nil }
        let unknown = F.evaluate(noEngineToday)
        #expect(!unknown.acuteActive)
        #expect(unknown.notEvaluable.contains(.acute) && !unknown.sources.contains(.acute))
        let knownRed = F.evaluate(F.replacing(noEngineToday, at: t - 2) { $0.engine = F.engine(red: true) })
        #expect(knownRed.acuteActive && knownRed.sources.contains(.acute) && !knownRed.notEvaluable.contains(.acute))
    }

    @Test("stepsDrift：步数行为发现当天起 7 天有效，第 8 天失效")
    func stepsDriftWindow() {
        let findingDay = 50
        let days = F.series(30...70) { index, draft in
            if index == findingDay { draft.engine = F.engine(stepsDecline: true) }
        }
        for t in 45...60 {
            let upToToday = days.filter { $0.dayIndex <= t }
            let evaluation = F.evaluate(upToToday)
            let expected = (findingDay...(findingDay + 6)).contains(t)
            #expect(evaluation.sources.contains(.stepsDrift) == expected, "t = \(t)")
            #expect(!evaluation.notEvaluable.contains(.stepsDrift))
        }
        // 窗内没有任何引擎输出也只是不成立，不是不可评估。
        let blind = F.series(40...50) { _, draft in draft.engine = nil }
        let blindEvaluation = F.evaluate(blind)
        #expect(!blindEvaluation.sources.contains(.stepsDrift) && !blindEvaluation.notEvaluable.contains(.stepsDrift))
    }
}
