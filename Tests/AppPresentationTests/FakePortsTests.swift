import AppCore
import AppPresentation
import FocusSession
import Foundation
import Ingestion
import Insights
import Testing

/// 端口各有一个假对象（编译即覆盖：假对象以协议类型出现；`InsightsPort` 的假对象随首页读数模型加上，例外 E6），且记录调用——模型测试据此断言
/// 「调用了几次」。
@Suite("假端口")
@MainActor
struct FakePortsTests {

    @Test("每个端口协议有假对象，记录调用")
    func everyPortHasARecordingFake() async throws {
        let entitlement = FakeEntitlementPort(entitlement: .neverSubscribed)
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
        #expect(await experimentPort.forecastScorecard() == nil)
        #expect(experiment.calls == ["experimentStatus", "forecastScorecard"])

        let insights = FakeInsightsPort()
        let insightsPort: any InsightsPort = insights
        #expect(await insightsPort.latestAgeWeekly() == nil)
        await #expect(throws: FakePortError.unscripted) {
            _ = try await insightsPort.exportWellness(audience: .doctor, days: Self.someDays, passphrase: "p")
        }
        #expect(insights.calls == ["latestAgeWeekly", "exportWellness"])

        let scenePortCalls: any ScenePort = scene
        #expect(try await scenePortCalls.latestSceneSnapshotIsUnsettled() == false)
        #expect(await scenePortCalls.backfillProgress() == nil)
        #expect(await scenePortCalls.todayDetail() == nil)
        #expect(scene.calls == ["consumeLanding", "latestSceneSnapshotIsUnsettled", "backfillProgress", "todayDetail"])
    }

    /// 导出要的日子（假端口不看）。
    private static let someDays = LocalDay(year: 2026, month: 10, day: 1)...LocalDay(year: 2026, month: 10, day: 9)

    @Test("设置端口：crossSourceStatus() 原样给出阶段 7 的跨源状态（状态、偏移、带、异常偏移、是否抑制；阶段 7 Task 5）")
    func settingsPortCarriesCrossSourceState() async {
        let settings = FakeSettingsPort()
        let port: any SettingsPort = settings
        #expect(await port.crossSourceStatus() == nil)

        settings.crossSource = CrossSourceRHRStatus(
            latestDate: "2026-10-12", recentDifferences: [2.5, 2.25],
            state: .shifted(since: "2026-10-01", offset: 9.5, band: 4.5...14.5, recentMedian: 2.25), unusualOffset: false
        )
        let shifted = await port.crossSourceStatus()
        #expect(shifted?.state.kind == .shifted)
        #expect(shifted?.offset == 9.5 && shifted?.band == 4.5...14.5)
        #expect(shifted?.suppressesRHRAlerts == true && shifted?.unusualOffset == false)

        settings.crossSource = CrossSourceRHRStatus(
            latestDate: "2026-10-12", recentDifferences: [], state: .consistent(offset: 27, band: 22...32), unusualOffset: true
        )
        let unusual = await port.crossSourceStatus()
        #expect(unusual?.unusualOffset == true && unusual?.suppressesRHRAlerts == false)
        #expect(settings.calls == ["crossSourceStatus", "crossSourceStatus", "crossSourceStatus"])
    }

    @Test("没编排结果的调用抛 unscripted（测试忘了编排会红，不会静默拿到假值）")
    func unscriptedCallsThrow() async {
        let entitlement = FakeEntitlementPort()
        await #expect(throws: FakePortError.unscripted) { _ = try await entitlement.entitlementProducts() }
        await #expect(throws: FakePortError.unscripted) { _ = try await entitlement.purchase(.lifetime) }
        #expect(entitlement.calls == ["entitlementProducts", "purchase(\(EntitlementProduct.lifetime.rawValue))"])
    }
}
