import Foundation
import Testing
@testable import AppCore

/// 通知授权在什么时候申请（规格 10.7 第五步「通知权限」；每一步都能「稍后」，设置页里能补做）。
@Suite("通知授权的时机", .serialized)
struct NotificationConsentTests {

    @Test("引导里点了「稍后」：引导结束后的启动工作不申请；点过「允许通知」也不再申请；没有记录（这版之前走完的引导）才补一次")
    func startupRequestFollowsOnboardingChoice() {
        #expect(!NotificationConsent.requestsAtStartup(choice: .deferred), "选了稍后就不在引导结束时申请")
        #expect(!NotificationConsent.requestsAtStartup(choice: .requested), "已申请过，系统已有决定")
        #expect(NotificationConsent.requestsAtStartup(choice: nil))
    }

    @Test("引导第五步的两个按钮记下的选择")
    func onboardingChoices() {
        #expect(NotificationConsent.choice(allowTapped: true) == .requested)
        #expect(NotificationConsent.choice(allowTapped: false) == .deferred)
    }

    @Test("设置页的手动入口：没问过 → 申请；拒绝过 → 去系统设置；已开 → 不给按钮")
    func settingsAction() {
        #expect(NotificationConsent.settingsAction(for: .notDetermined) == .request)
        #expect(NotificationConsent.settingsAction(for: .denied) == .openSystemSettings)
        #expect(NotificationConsent.settingsAction(for: .allowed) == nil)
    }

    @Test("选择随偏好存 App Group：往返相等；旧 JSON 没有这个键为 nil")
    func choicePersists() {
        let defaults = makeDefaults()
        var preferences = AppPreferences(onboardingCompleted: true)
        preferences.notificationChoice = .deferred
        preferences.save(to: defaults)
        #expect(AppPreferences.load(from: defaults).notificationChoice == .deferred)

        defaults.defaults.set(Data(#"{"onboardingCompleted":true}"#.utf8), forKey: AppCoreConstants.Settings.preferencesDefaultsKey)
        #expect(AppPreferences.load(from: defaults).notificationChoice == nil)
        #expect(AppPreferences().notificationChoice == nil)
    }
}
