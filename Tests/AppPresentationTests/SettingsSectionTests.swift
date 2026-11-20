import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置根的节（阶段 6 第 3.4 节；裁定 R-P6-9：锁定时整个设置照常可用）。
@Suite("设置根的节")
struct SettingsSectionTests {

    static let at = Date(timeIntervalSince1970: 1_790_000_000)
    static let states: [EntitlementState?] = [
        nil, .neverSubscribed, .trialUntil(at), .expired(endedAt: at, wasTrial: true), .unlocked, .revoked(at: at),
    ]

    @Test("设置根：锁定时仍能构造全部节（不依赖权益），顺序同第 3.4 节")
    func everyEntitlementStateGetsAllSections() {
        let expected: [SettingsSection] = [.purchase, .connections, .you, .sceneFocus, .notifications, .data, .about]
        for state in Self.states {
            #expect(SettingsSection.sections(for: state, purchasesAvailable: true) == expected, "\(String(describing: state))")
        }
    }

    @Test("Purchase-free build: no purchase section in any entitlement state; the other six keep their order")
    func purchaseFreeBuildHasNoPurchaseSection() {
        let expected: [SettingsSection] = [.connections, .you, .sceneFocus, .notifications, .data, .about]
        for state in Self.states {
            #expect(SettingsSection.sections(for: state, purchasesAvailable: false) == expected, "\(String(describing: state))")
        }
    }
}
