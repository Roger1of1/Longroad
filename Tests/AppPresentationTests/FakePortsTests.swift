import AppCore
import AppPresentation
import FocusSession
import Foundation
import Testing

/// 十个端口各有一个假对象（编译即覆盖：假对象以协议类型出现），且记录调用——车道的模型测试据此断言「调用了几次」。
@Suite("假端口")
@MainActor
struct FakePortsTests {

    @Test("每个端口协议有假对象，记录调用")
    func everyPortHasARecordingFake() async throws {
        let entitlement = FakeEntitlementPort(entitlement: .trialAvailable)
        let entitlementPort: any EntitlementPort = entitlement
        try await entitlementPort.restorePurchases()
        #expect(entitlement.calls == ["restorePurchases"])

        let whoop = FakeWhoopConnectionPort()
        let whoopPort: any WhoopConnectionPort = whoop
        try await whoopPort.saveWhoopCredentials(clientID: "id", clientSecret: "")
        #expect(whoop.calls == ["saveWhoopCredentials"] && whoop.savedCredentials.map(\.clientSecret) == [""])

        let health = FakeHealthAccessPort()
        let healthPort: any HealthAccessPort = health
        await healthPort.requestHealthAccess()
        #expect(health.calls == ["requestHealthAccess"] && health.requested == true)

        let settings = FakeSettingsPort()
        let settingsPort: any SettingsPort = settings
        settingsPort.updatePreferences { $0.hidesAgeLine = true }
        #expect(settings.calls == ["updatePreferences"] && settings.preferences.hidesAgeLine)

        let permission = FakeNotificationPermissionPort()
        let permissionPort: any NotificationPermissionPort = permission
        permissionPort.deferNotificationAuthorization()
        #expect(permission.calls == ["deferNotificationAuthorization"])

        let onboarding = FakeOnboardingPort()
        let onboardingPort: any OnboardingPort = onboarding
        await onboardingPort.completeOnboarding()
        #expect(onboarding.calls == ["completeOnboarding"] && onboarding.onboardingCompleted)

        let data = FakeDataRightsPort()
        let dataPort: any DataRightsPort = data
        try await dataPort.deleteAllData()
        #expect(data.calls == ["deleteAllData"])

        let scene = FakeScenePort()
        scene.pendingLanding = NotificationLanding(notificationID: "weekly.1", kind: .weekly, title: "t", body: "b")
        let scenePort: any ScenePort = scene
        scenePort.consumeLanding()
        #expect(scene.calls == ["consumeLanding"] && scene.pendingLanding == nil)

        let focus = FakeFocusPort(defaults: try FakeDefaults.make())
        let focusPort: any FocusPort = focus
        let id = UUID()
        await focusPort.rateSegment(sessionID: id, readingIndex: 2, rating: try #require(SelfRating(rawValue: 4)))
        #expect(focus.calls == ["rateSegment"] && focus.segmentRatings.map(\.readingIndex) == [2])

        let experiment = FakeExperimentStatusPort()
        let experimentPort: any ExperimentStatusPort = experiment
        #expect(await experimentPort.experimentStatus() == ExperimentDisplay(availability: .unavailable))
        #expect(experiment.calls == ["experimentStatus"])
    }

    @Test("没编排结果的调用抛 unscripted（测试忘了编排会红，不会静默拿到假值）")
    func unscriptedCallsThrow() async {
        let entitlement = FakeEntitlementPort()
        await #expect(throws: FakePortError.unscripted) { _ = try await entitlement.entitlementProducts() }
        await #expect(throws: FakePortError.unscripted) { _ = try await entitlement.purchase(.unlock) }
        #expect(entitlement.calls == ["entitlementProducts", "purchase(\(EntitlementProduct.unlock.rawValue))"])
    }
}
