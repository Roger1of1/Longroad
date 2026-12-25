import Experiment
import FocusSession
import Foundation
import Ingestion
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 备份的 App Group 段（阶段 4 收口「备份覆盖面」，`AppStateBackup`）：导出取哪些键、导入怎么逐项写回、导出 → 导入往返逐字段相等。
@Suite("备份的 App Group 段", .serialized)
struct AppStateBackupTests {

    /// 源设备上的六项：每个字段都不取默认值——写回漏了哪个字段，逐字段比对就红。
    enum Source {
        /// 大于 2⁶³：`UserDefaults` 的整数走 Int64，钉住「十进制字符串」这条存法。
        static let seed: UInt64 = 18_446_744_073_709_551_557
        static let settings = ProfileSettings(
            isRegularlyTrained: true, lifeTableRegion: "JP", vo2MaxCalibration: 48.5, vo2MaxCalibrationOffset: 2.25,
            sleepRHRReferenceOverride: 52,
            whoopHardwareChanges: [Fixture.at(day: -100, hour: 12), Fixture.at(day: -90, hour: 12)]
        )
        static let preferences = AppPreferences(
            hidesAgeLine: true, selfRatingEnabled: false, defersAcuteAlertsToWhoop: true,
            rhythmOverrides: RhythmOverrides(
                go: Rhythm(readingMinutes: 40, walkingMinutes: 6), care: Rhythm(readingMinutes: 20, walkingMinutes: 10)
            ),
            onboardingCompleted: true, notificationChoice: .requested, experimentEnabled: false, healthChoice: .requested
        )
        static let lifecycle = ExperimentLifecycleState(
            startedAt: Fixture.at(day: -180, hour: 20), modes: [.walkLength: .fixedHigh], streak: [.readingInterval: -2],
            concludedAt: [.walkLength: Fixture.at(day: -30, hour: 0)], lastAnalyzedWeek: 2_900,
            votedThrough: [.readingInterval: Fixture.at(day: -3, hour: 21)]
        )
        static var forecast: ForecastCalibrationState {
            var parameters = ForecastParameters.initial
            parameters.theta += 0.05
            parameters.a12 -= 0.02
            parameters.e0General -= 0.05
            parameters.sleepDebtKappa = 0.012
            return ForecastCalibrationState(parameters: parameters, lastRunAt: Fixture.at(day: -10, hour: 0))
        }
        static let readiness: Set<NotificationLayer> = [.longTerm, .behavior]

        /// 按各类型自己的存法写进 App Group（与生产的写方同一口径）。
        static func write(into defaults: SharedDefaults) throws {
            defaults.defaults.set(String(seed), forKey: EngineSeed.defaultsKey)
            settings.save(to: defaults.defaults)
            preferences.save(to: defaults)
            try lifecycle.save(to: defaults)
            try forecast.save(to: defaults)
            NotificationReadiness.save(readiness, to: defaults)
        }
    }

    /// 不进备份的键（`AppStateBackup` 类型注释「不进备份」）。`"widget.ageLineUntil"` 是 `WidgetCoreConstants.Defaults.ageLineUntilKey`
    ///（本测试 target 不链接 WidgetCore，写字面量）。
    static let deviceLocalKeys: [String] = [
        UserDefaultsRequestBudgetStore.defaultsKey,
        AppCoreConstants.Notification.acuteBudgetDefaultsKey,
        AppCoreConstants.Notification.weeklyPendingDefaultsKey,
        AppCoreConstants.Settings.ratingPromptDismissalsKey,
        WeeklyJobRunner.key(ExperimentAnalysisJob.jobID),
        WeeklyJobRunner.key(ForecastCalibrationJob.jobID),
        AppCoreConstants.Reload.defaultsKey,
        AppCoreConstants.Intraday.baselineCacheKey,
        AppCoreConstants.Intraday.recognitionDefaultsKey,
        AppCoreConstants.Reload.lastReloadDefaultsKey,
        AppCoreConstants.Events.degradationLedgerDefaultsKey,
        "widget.ageLineUntil",
        // WG-1: `WidgetCoreConstants.Defaults.freshPictureKey`, the widget's Smart Stack relevance mark.
        "widget.freshPicture",
        // `WidgetCoreConstants.Defaults.tapKey`, the widget's own count of the touches it answered (25 December 2026).
        "widget.tap",
        // 阶段 4b 收口闸：校准状态照已导出的校准事件恢复（`ActionServiceTests.recordedCalibrationIsTheSourceOfState`）；周候选是缓存。
        AppCoreConstants.Action.calibrationDefaultsKey,
        AppCoreConstants.Action.weeklyCacheDefaultsKey,
        // 阶段 5 收口闸：B、C 两线新加的键（`AppStateBackup` 类型注释「不进备份」逐个给了理由）。
        UserDefaultsWhoopTrafficStore.defaultsKey,
        AppCoreConstants.Diagnostics.backgroundRefreshStatsKey,
        AppCoreConstants.Diagnostics.observerDeliveriesKey,
        AppCoreConstants.Entitlement.accessDefaultsKey,
        AppCoreConstants.Entitlement.highWaterMarkDefaultsKey,
        AppCoreConstants.Entitlement.lockedSinceDefaultsKey,
        AppCoreConstants.DataRights.installMarkerDefaultsKey,
    ]

    private static let allRestored = AppStateRestore(
        engineSeed: .restored, profileSettings: .restored, preferences: .restored,
        experimentLifecycle: .restored, forecastCalibration: .restored, notificationReadiness: .restored
    )

    private func withoutExportedAt(_ envelope: ExportEnvelope) -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: envelope.schemaVersion, engineVersion: envelope.engineVersion, exportedAt: Date(timeIntervalSince1970: 0),
            observations: envelope.observations, settlements: envelope.settlements, events: envelope.events,
            journalTags: envelope.journalTags, sceneSnapshots: envelope.sceneSnapshots, focusSessions: envelope.focusSessions,
            experimentUnits: envelope.experimentUnits
        )
    }

    // MARK: - 往返

    @Test("往返：源设备导出 → 加密文件 → 新容器与新 UserDefaults 导入 → 六项逐字段相等；偏好的两项本机字段与设备本地的键不随备份走")
    func roundTripIntoFreshInstall() async throws {
        // 源设备：库里有表，App Group 六项 + 全部设备本地键。
        let sourceStore = try Fixture.makeStore()
        let sourceDefaults = makeDefaults()
        try Source.write(into: sourceDefaults)
        for key in Self.deviceLocalKeys {
            sourceDefaults.defaults.set(Data("device-local".utf8), forKey: key)
        }
        // 睡眠 7.5 小时（23:30 入睡）：观测按 observedAt 导出，与周期起点（23:00）同一时刻的两行在两次导出里顺序未定义。
        _ = try await sourceStore.ingest(cycle: Fixture.cycle(startDay: 0), fetchedAt: Fixture.day0)
        _ = try await sourceStore.ingest(sleep: Fixture.sleep(endDay: 0, hours: 7.5), fetchedAt: Fixture.day0)
        try await sourceStore.upsertSettlement(try Fixture.settlement())

        let exported = try await sourceStore.exportEnvelope(appState: AppStateBackup.capture(from: sourceDefaults))
        let backup = try VitalsExport.decrypt(VitalsExport.encrypt(exported, passphrase: "pw", iterations: 1_000), passphrase: "pw")
        #expect(backup.appState == exported.appState)

        // 目标：新装机，走完引导、通知选了「稍后」，已经生成了自己的种子。
        let targetStore = try Fixture.makeStore()
        let targetDefaults = makeDefaults()
        targetDefaults.defaults.set("42", forKey: EngineSeed.defaultsKey)
        AppPreferences(onboardingCompleted: true, notificationChoice: .deferred, healthChoice: .deferred).save(to: targetDefaults)

        // 先表后 App Group（组合根的顺序）。
        _ = try await targetStore.importEnvelope(backup)
        let restore = AppStateBackup.restore(try #require(backup.appState), into: targetDefaults)

        #expect(restore == Self.allRestored)
        #expect(restore.restoredCount == 6)
        #expect(restore.requiresEngineRebuild)
        #expect(EngineSeed.loadOrCreate(defaults: targetDefaults.defaults) { 0 } == Source.seed)
        #expect(ProfileSettings.load(from: targetDefaults.defaults) == Source.settings)
        #expect(ExperimentLifecycleState.load(from: targetDefaults) == Source.lifecycle)
        #expect(ForecastCalibrationState.load(from: targetDefaults) == Source.forecast)
        #expect(NotificationReadiness.load(from: targetDefaults) == Source.readiness)
        // 偏好：五项取源设备的，引导完成与通知授权选择是本机这次安装的。
        let preferences = AppPreferences.load(from: targetDefaults)
        #expect(preferences.hidesAgeLine == Source.preferences.hidesAgeLine)
        #expect(preferences.selfRatingEnabled == Source.preferences.selfRatingEnabled)
        #expect(preferences.defersAcuteAlertsToWhoop == Source.preferences.defersAcuteAlertsToWhoop)
        #expect(preferences.rhythmOverrides == Source.preferences.rhythmOverrides)
        #expect(preferences.experimentEnabled == Source.preferences.experimentEnabled)
        #expect(preferences.onboardingCompleted)
        #expect(preferences.notificationChoice == .deferred)
        #expect(preferences.healthChoice == .deferred, "what was said about Health on this installation")
        // 设备本地的键一个都没带过来。
        for key in Self.deviceLocalKeys {
            #expect(targetDefaults.defaults.object(forKey: key) == nil, "\(key) 不该随备份走")
        }
        // 表照常逐字段相等（Storage 的往返测试另有全表覆盖）。
        #expect(withoutExportedAt(try await targetStore.exportEnvelope()) == withoutExportedAt(exported))

        // 同一份再写回一次：六项全 unchanged，不重建引擎。
        let again = AppStateBackup.restore(try #require(backup.appState), into: targetDefaults)
        #expect(again.outcomes == Array(repeating: .unchanged, count: 6))
        #expect(!again.requiresEngineRebuild)
    }

    // MARK: - 导出

    @Test("导出：六项取 App Group 的原样字节，设备本地的键不看；没存过为 nil，解不开的不进备份；种子规整成十进制串")
    func captureTakesStoredBytesOnly() throws {
        let onlyLocal = makeDefaults()
        for key in Self.deviceLocalKeys {
            onlyLocal.defaults.set(Data("device-local".utf8), forKey: key)
        }
        #expect(AppStateBackup.capture(from: onlyLocal) == ExportEnvelope.AppState())

        let defaults = makeDefaults()
        try Source.write(into: defaults)
        let captured = AppStateBackup.capture(from: defaults)
        #expect(captured.engineSeed == "18446744073709551557")
        #expect(captured.profileSettings == defaults.data(forKey: ProfileSettings.defaultsKey))
        #expect(captured.preferences == defaults.data(forKey: AppCoreConstants.Settings.preferencesDefaultsKey))
        #expect(captured.experimentLifecycle == defaults.data(forKey: AppCoreConstants.ExperimentData.lifecycleDefaultsKey))
        #expect(captured.forecastCalibration == defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey))
        #expect(captured.notificationReadiness == defaults.data(forKey: AppCoreConstants.Notification.readinessDefaultsKey))
        #expect(captured.profileSettings != nil && captured.forecastCalibration != nil)

        // 本 app 自己也解不开的字节（`load` 会退回默认）不进备份；其余照取。
        defaults.set(Data("garbage".utf8), forKey: AppCoreConstants.ExperimentData.lifecycleDefaultsKey)
        defaults.defaults.set("not-a-number", forKey: EngineSeed.defaultsKey)
        let broken = AppStateBackup.capture(from: defaults)
        #expect(broken.experimentLifecycle == nil)
        #expect(broken.engineSeed == nil)
        #expect(broken.profileSettings == captured.profileSettings)
    }

    // MARK: - 写回的逐项规则

    @Test("写回：缺项不动本地；解不开的项不动本地、记 invalid，不触发重建")
    func restoreLeavesLocalForAbsentAndInvalid() throws {
        let defaults = makeDefaults()
        try Source.write(into: defaults)
        let before = AppStateBackup.capture(from: defaults)

        let absent = AppStateBackup.restore(ExportEnvelope.AppState(), into: defaults)
        #expect(absent.outcomes == Array(repeating: .absent, count: 6))
        #expect(AppStateBackup.capture(from: defaults) == before)

        let garbage = ExportEnvelope.AppState(
            engineSeed: "-1", profileSettings: Data("{".utf8), preferences: Data("[]".utf8),
            experimentLifecycle: Data("null".utf8), forecastCalibration: Data("{}".utf8), notificationReadiness: Data("{}".utf8)
        )
        let invalid = AppStateBackup.restore(garbage, into: defaults)
        #expect(invalid.outcomes == Array(repeating: .invalid, count: 6))
        #expect(!invalid.requiresEngineRebuild)
        #expect(invalid.restoredCount == 0)
        #expect(AppStateBackup.capture(from: defaults) == before)
    }

    @Test("写回：更早版本写的字节（缺后来加的键：换设备日期、实验开关、votedThrough）照样解开写回，缺的键取初值")
    func restoreAcceptsOlderEncodings() throws {
        let defaults = makeDefaults()
        let older = ExportEnvelope.AppState(
            engineSeed: "123",
            // 阶段 3 的档案项：没有 whoopHardwareChanges。
            profileSettings: Data(#"{"isRegularlyTrained":true,"lifeTableRegion":"CN","vo2MaxCalibration":45}"#.utf8),
            // 阶段 3 的偏好：没有 experimentEnabled、notificationChoice。
            preferences: Data(
                #"{"defersAcuteAlertsToWhoop":true,"hidesAgeLine":true,"onboardingCompleted":true,"rhythmOverrides":{},"selfRatingEnabled":false}"#
                    .utf8
            ),
            // Task 10 最初的生命周期：没有 votedThrough。
            experimentLifecycle: Data(#"{"lastAnalyzedWeek":2890,"modes":{"readingInterval":"fixedLow"},"startedAt":1760000000}"#.utf8),
            forecastCalibration: try CanonicalJSON.encode(ForecastCalibrationState.initial),
            notificationReadiness: Data(#"["acute"]"#.utf8)
        )
        let result = AppStateBackup.restore(older, into: defaults)
        // 预报是初值、与没存过的本地相同 → unchanged；其余写回。
        #expect(result == AppStateRestore(
            engineSeed: .restored, profileSettings: .restored, preferences: .restored,
            experimentLifecycle: .restored, forecastCalibration: .unchanged, notificationReadiness: .restored
        ))
        #expect(EngineSeed.loadOrCreate(defaults: defaults.defaults) { 0 } == 123)
        #expect(ProfileSettings.load(from: defaults.defaults)
            == ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "CN", vo2MaxCalibration: 45))
        let preferences = AppPreferences.load(from: defaults)
        #expect(preferences.hidesAgeLine && !preferences.selfRatingEnabled && preferences.defersAcuteAlertsToWhoop)
        #expect(preferences.experimentEnabled)   // 缺键取初值 true
        #expect(!preferences.onboardingCompleted)   // 本机字段不取备份的
        #expect(ExperimentLifecycleState.load(from: defaults) == ExperimentLifecycleState(
            startedAt: Date(timeIntervalSince1970: 1_760_000_000), modes: [.readingInterval: .fixedLow], lastAnalyzedWeek: 2_890
        ))
        #expect(NotificationReadiness.load(from: defaults) == [.acute])
    }

    @Test("偏好：备份与本地只差引导完成、通知授权选择、健康选择这几项本机字段时不写（unchanged）")
    func preferencesDifferingOnlyInDeviceFieldsAreUnchanged() throws {
        let defaults = makeDefaults()
        let local = AppPreferences(hidesAgeLine: true, onboardingCompleted: true, notificationChoice: .deferred, healthChoice: .deferred)
        local.save(to: defaults)
        let backup = AppPreferences(hidesAgeLine: true, onboardingCompleted: false, notificationChoice: .requested, healthChoice: .requested)
        let state = ExportEnvelope.AppState(preferences: try JSONEncoder().encode(backup))
        #expect(AppStateBackup.restore(state, into: defaults).preferences == .unchanged)
        #expect(AppPreferences.load(from: defaults) == local)
    }

    @Test("实验生命周期：同一场实验（startedAt 相同）而本地推进得更远则保留本地；起点不同、本地更旧、本地还没开始都按备份写回")
    func lifecycleNeverRegressesTheSameExperiment() throws {
        let backup = Source.lifecycle
        let state = ExportEnvelope.AppState(experimentLifecycle: try ExperimentCodec.encode(backup))

        // 同一台设备导入更早的备份：本地是同一场实验、多推进了 5 周且又定了一个因子——不退回。
        var newer = backup
        newer.lastAnalyzedWeek = 2_905
        newer.modes[.readingInterval] = .fixedLow
        let sameDevice = makeDefaults()
        try newer.save(to: sameDevice)
        #expect(AppStateBackup.restore(state, into: sameDevice).experimentLifecycle == .keptLocal)
        #expect(ExperimentLifecycleState.load(from: sameDevice) == newer)

        // 新装机上自己开始了一场（起点更晚、周序号更大）：不是同一场，按备份写回。
        let newDevice = makeDefaults()
        try ExperimentLifecycleState(startedAt: Fixture.at(day: -7, hour: 20), lastAnalyzedWeek: 2_910).save(to: newDevice)
        #expect(AppStateBackup.restore(state, into: newDevice).experimentLifecycle == .restored)
        #expect(ExperimentLifecycleState.load(from: newDevice) == backup)

        // 同一场实验、本地更旧：按备份写回。
        var older = backup
        older.lastAnalyzedWeek = 2_895
        let behind = makeDefaults()
        try older.save(to: behind)
        #expect(AppStateBackup.restore(state, into: behind).experimentLifecycle == .restored)
        #expect(ExperimentLifecycleState.load(from: behind) == backup)

        // 本地还没随机化过（startedAt nil），哪怕周序号更大：没有可比的同一场实验，按备份写回。
        let notStarted = makeDefaults()
        try ExperimentLifecycleState(lastAnalyzedWeek: 2_999).save(to: notStarted)
        #expect(AppStateBackup.restore(state, into: notStarted).experimentLifecycle == .restored)
        #expect(ExperimentLifecycleState.load(from: notStarted) == backup)
    }

    @Test("写回了生命周期或精神预报状态就清掉对应周任务的记号（下一次结算按恢复的状态重判到期）；没写回的不清")
    func restoredStatesClearTheirWeeklyJobMarkers() async throws {
        let experimentKey = WeeklyJobRunner.key(ExperimentAnalysisJob.jobID)
        let forecastKey = WeeklyJobRunner.key(ForecastCalibrationJob.jobID)
        let defaults = makeDefaults()
        defaults.defaults.set(2_910, forKey: experimentKey)
        defaults.defaults.set(2_910, forKey: forecastKey)

        // 只带预报：只清预报的记号。
        let forecastOnly = ExportEnvelope.AppState(forecastCalibration: try CanonicalJSON.encode(Source.forecast))
        #expect(AppStateBackup.restore(forecastOnly, into: defaults).forecastCalibration == .restored)
        #expect(defaults.defaults.object(forKey: forecastKey) == nil)
        #expect(defaults.defaults.object(forKey: experimentKey) as? Int == 2_910)

        // 生命周期保留本地（keptLocal）：记号不清。
        var newer = Source.lifecycle
        newer.lastAnalyzedWeek = 2_905
        try newer.save(to: defaults)
        let lifecycleState = ExportEnvelope.AppState(experimentLifecycle: try ExperimentCodec.encode(Source.lifecycle))
        #expect(AppStateBackup.restore(lifecycleState, into: defaults).experimentLifecycle == .keptLocal)
        #expect(defaults.defaults.object(forKey: experimentKey) as? Int == 2_910)

        // 生命周期写回：记号清掉，运行器视为从没跑过、下一次必判到期。
        try ExperimentLifecycleState.initial.save(to: defaults)
        #expect(AppStateBackup.restore(lifecycleState, into: defaults).experimentLifecycle == .restored)
        #expect(defaults.defaults.object(forKey: experimentKey) == nil)
        let runner = WeeklyJobRunner(defaults: defaults, now: { Fixture.day0 }, calendar: Fixture.calendar)
        #expect(await runner.lastSuccessfulWeek(jobID: ExperimentAnalysisJob.jobID) == nil)
    }
}
