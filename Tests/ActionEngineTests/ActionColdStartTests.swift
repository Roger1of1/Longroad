import Foundation
import Testing
@testable import ActionEngine

@Suite("冷启动开放（规格 8.4、14）")
struct ActionColdStartTests {

    static func open(
        _ action: ActionID, days: Int = 0, hrvNights: Int = 0, longTerm: Bool = false, source: TriggerSource? = nil
    ) -> Bool {
        ActionColdStart.isOpen(action, daysSinceFirstScored: days, hrvNights: hrvNights, longTermActive: longTerm, source: source)
    }

    @Test("冷启动开放：第 41 天 A/B/C 关、第 42 天开；D 看 HRV 夜 18 / 19；W 两个开放点")
    func openingSchedule() {
        // E 恒开（0–6 周「只有 E 与急性分支」）。
        #expect(Self.open(.hold))
        // A、B、C：第 6 周（42 天）起；HRV 夜数与长期层不影响。
        for action in [ActionID.walk, .bedtime, .extraSleep] {
            #expect(!Self.open(action, days: 41, hrvNights: 200, longTerm: true), "\(action)")
            #expect(Self.open(action, days: 42), "\(action)")
        }
        // D：HRV 基线约 19 有效夜；与日历天无关。
        #expect(!Self.open(.easyDay, days: 400, hrvNights: 18))
        #expect(Self.open(.easyDay, days: 0, hrvNights: 19))
        // W 的 VO2 过期来源：第 12 周（84 天）起。
        #expect(!Self.open(.weeklyAerobic, days: 83, source: .vo2Stale))
        #expect(Self.open(.weeklyAerobic, days: 84, source: .vo2Stale))
        // W 的长期层来源：长期层启用（第 27 周）即开，与天数无关。
        #expect(!Self.open(.weeklyAerobic, days: 400, longTerm: false, source: .aerobicDecline))
        #expect(Self.open(.weeklyAerobic, days: 0, longTerm: true, source: .aerobicDecline))
        // 不指明来源：任一开放点到了即开。
        #expect(!Self.open(.weeklyAerobic, days: 83))
        #expect(Self.open(.weeklyAerobic, days: 84))
        #expect(Self.open(.weeklyAerobic, days: 0, longTerm: true))
        // 来源与动作不配（日源配 W）：不开。
        #expect(!Self.open(.weeklyAerobic, days: 400, longTerm: true, source: .stepsDrift))
    }
}
