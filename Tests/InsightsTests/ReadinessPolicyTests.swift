import Foundation
import Testing
import VitalsCore
@testable import Insights

/// 显示档（Task 19，裁定 R-P7-6）。
@Suite("ReadinessPolicy：低把握与可能不对劲只朝 Steady 收，likely → Recover")
struct ReadinessPolicyTests {

    private func display(_ sustained: StatusTier, _ confidence: ConfidenceLevel?, _ grade: OffSignalGrade) -> (StatusTier, DisplayAdjustment?) {
        let result = ReadinessPolicy.displayTier(sustained: sustained, confidence: confidence, offSignal: grade)
        return (result.tier, result.adjustment)
    }

    @Test("显示档：low 置信的 Go → Steady（lowConfidence）")
    func lowConfidenceGo() {
        #expect(display(.go, .low, .none) == (.steady, .lowConfidence))
    }

    @Test("显示档：low 置信的 Care → Steady（lowConfidence）")
    func lowConfidenceCare() {
        #expect(display(.care, .low, .none) == (.steady, .lowConfidence))
    }

    @Test("显示档：low 置信的 Recover 不动；Steady 本来就在中间")
    func lowConfidenceRecoverAndSteady() {
        #expect(display(.recover, .low, .none) == (.recover, nil))
        #expect(display(.steady, .low, .none) == (.steady, nil))
    }

    @Test("显示档：possible 的 Go → Steady（possibleOffSignal）；possible 只是上限，Care / Recover 不动")
    func possibleCapsAtSteady() {
        #expect(display(.go, .high, .possible) == (.steady, .possibleOffSignal))
        #expect(display(.care, .high, .possible) == (.care, nil))
        #expect(display(.recover, .medium, .possible) == (.recover, nil))
        // 两条都能收时记先列的 lowConfidence（R-P7-6 的次序）。
        #expect(display(.go, .low, .possible) == (.steady, .lowConfidence))
    }

    @Test("显示档：likely → Recover（持续档已是 Recover 时不记调整），与置信无关")
    func likelyIsRecover() {
        for sustained in StatusTier.allCases {
            for confidence in [nil] + ConfidenceLevel.allCases.map(Optional.some) {
                let result = display(sustained, confidence, .likely)
                #expect(result.0 == .recover)
                #expect(result.1 == (sustained == .recover ? nil : .possibleOffSignal))
            }
        }
    }

    @Test("显示档：high / medium 置信 + none → 持续档原样、没有调整")
    func confidentAndNoneKeepsSustained() {
        for sustained in StatusTier.allCases {
            #expect(display(sustained, .high, .none) == (sustained, nil))
            #expect(display(sustained, .medium, .none) == (sustained, nil))
        }
    }

    @Test("规则只朝 Steady 收（性质测试：none / possible 下显示档与持续档同侧或为 Steady，且离 Steady 不更远；有调整 ⇔ 档变了）")
    func onlyTowardSteady() {
        let steady = StatusTier.steady.rawValue
        for sustained in StatusTier.allCases {
            for confidence in [nil] + ConfidenceLevel.allCases.map(Optional.some) {
                for grade in [OffSignalGrade.none, .possible] {
                    let (tier, adjustment) = display(sustained, confidence, grade)
                    let before = sustained.rawValue - steady
                    let after = tier.rawValue - steady
                    #expect(after == 0 || after.signum() == before.signum(), "\(sustained) \(String(describing: confidence)) \(grade)")
                    #expect(abs(after) <= abs(before))
                    #expect((adjustment != nil) == (tier != sustained))
                }
            }
        }
    }
}
