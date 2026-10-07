import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置根的节（阶段 6 第 3.4 节；裁定 R-P6-9：锁定时整个设置照常可用）。
@Suite("设置根的节")
struct SettingsSectionTests {

    @Test("设置根：锁定时仍能构造全部节（不依赖权益），顺序同第 3.4 节")
    func everyEntitlementStateGetsAllSections() {
        let at = Date(timeIntervalSince1970: 1_790_000_000)
        let states: [EntitlementState?] = [
            nil, .trialAvailable, .trialActive(until: at), .trialExpired(endedAt: at), .unlocked, .revoked(at: at),
        ]
        let expected: [SettingsSection] = [.purchase, .connections, .you, .sceneFocus, .notifications, .data, .about]
        for state in states {
            #expect(SettingsSection.sections(for: state) == expected, "\(String(describing: state))")
        }
    }
}
