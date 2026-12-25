import Experiment
import Foundation
import Ingestion
import os
import SceneEngine
import Storage
import VitalsCore

/// 加密备份里 App Group 那一段（`ExportEnvelope.AppState`）的取与还（阶段 4 收口「备份覆盖面」）。
///
/// SwiftData 库不进 iCloud Backup，加密导出是唯一的备份与换机路径（规格 11.1）；阶段 3/4 有几样持久状态存在 App Group 的
/// UserDefaults 而不在库里，原先不进备份，卸载重装再导入就丢了。这里逐个裁定 App Group 里的键（2026-09-24 全仓 grep；阶段 4b 收口闸补裁动作引擎的两个键；
/// 阶段 5 收口闸补裁 B 线的四个键，C 线的两个已在；阶段 5 的六个键全部不进）。
///
/// # 进备份（用户或本人数据决定的、换一台设备仍然成立的状态）
///
/// - `"engine.seed"`（`EngineSeed`）：引擎的 AR(1) 校准种子。换了种子，同一份观测重放出的 CUSUM 阈值不再逐位相同——
///   重装后重放出的急性层就不是源设备上的那一个。
/// - `"profile.settings"`（`ProfileSettings`）**六个字段全带**：训练者（自述）、寿命表 / 假日地区（显式选的；nil 仍是「跟随设备地区」，
///   原样带过去在新设备上照旧跟随）、VO2 max 校准值、校准偏置（规格 6.3「一次算好、不每周重算」：不带的话新设备按导入那一刻的
///   读数重算，正是规格要避免的钉死）、睡眠 RHR 参照、WHOOP 换设备时刻（引擎输入，丢了重放就把设备阶跃当成生理变化）。
///   没有一个是设备本地的偏好。
/// - `"experiment.lifecycle"`（`ExperimentLifecycleState`）：已定案的因子、连续计数、`votedThrough`、一年期起点。路径相关，
///   从实验单元重算不出来（每周一票，要逐周重放）。
/// - `"forecast.calibration"`（`ForecastCalibrationState`）：精神预报个人参数。校准每 4 周只挪一格，参数是一条走过的路径，
///   从标签重算不出来。
/// - `"notification.readiness"`（`NotificationReadiness`）：哪些检测器层可以推送。依据是本人数据的回放（规格 13），不是设备；
///   不带的话重装会把回放不达标、已经关掉的层悄悄重新打开。
/// - `"app.preferences"`（`AppPreferences`）**只取六项**：走动节奏覆盖、实验开关、自评开关、隐藏年龄行、急性预警交给 WHOOP、
///   关闭身体年龄（阶段 7 Task 7）——
///   都是本人的选择，其中实验开关与「急性交给 WHOOP」不带会在重装后悄悄恢复随机化与急性推送。
///   **不取两项**：`onboardingCompleted` 与 `notificationChoice` 记的是本机这次安装走过的引导与系统通知授权（授权按安装计），
///   新设备上以本地为准。备份里带的是整份 JSON（源设备上存的原样字节），取舍在写回时做。
///   Not taken either, for the same reason: `healthChoice` (25 December 2026, D-UI-25), what was said about Health on this installation.
///   A device whose person was only looking around ends that with the import itself (`HealthConsent.choice(withoutSampleDay:)`, in
///   `AppEnvironment.importEncryptedBackup`), not with a value from the other device.
///
/// # 不进备份（设备本地、时效性、或可重建）
///
/// - `"whoop.requestBudget"`：WHOOP 请求的当地日预算，按天清零，只约束本机的请求节奏。
/// - `"whoop.traffic"`（`WhoopTrafficState`，阶段 5 C 线）：WHOOP 退避闸、轮询记号与限流计数——本机的请求节奏与运维统计。
/// - `"diagnostics.backgroundRefresh"`（`BackgroundRefreshStats`）与 App Group 下的 `Diagnostics/` 目录（MetricKit 载荷，
///   `DiagnosticsArchive`）：本机的运维诊断，带到新设备只会误导（裁定 R-P5-C2；目录另外排除 iCloud 备份）。
/// - `"diagnostics.observerDeliveries"` (`ObserverDeliveryCounts`, research BG-1, 1 November 2026): this device's HealthKit
///   observer deliveries per type and day, diagnostics for the same reason.
/// - `"entitlement.access"`（`EntitlementAccessCache`）、`"entitlement.highWaterMark"`、`"entitlement.lockedSince"`（阶段 5 B 线，
///   裁定 R-P5-B8）：权益的真相在 App Store，访问缓存每次判定都重写；本机见过的最晚时刻是这台设备时钟的下限，带到新设备没有意义；
///   锁定起点只在本机判断要不要重开回填。
/// - `"install.marker"`（`InstallMarker`，R-P5-B13）：这一次安装清过 Keychain 残留的记号。带进备份、写回到一台新装机上，会让它跳过
///   清残留——写回的一侧必须以本机为准。
/// - 数据删除的墓碑（`"dataRights.pendingErasure"`）在 app 私有的 `UserDefaults.standard`、不在 App Group，本来就不在这里的取舍范围。
/// - `"notification.acuteBudget"`：急性红色的日上限计数；通知送达的是旧设备，带过来会错压新设备当天该推的一条。
/// - `"notification.weeklyPending"`：本机通知中心里预约着的那条周报，旧设备的预约在新设备上不存在。
/// - `"notification.bloodPressurePrompted"` (2026-10-08 to 1 November 2026): the Apple Watch blood pressure notification already
///   followed by the "Consider checking your blood pressure" prompt. The prompt is gone (decision 12, F1), so nothing writes or
///   reads the key any more; a value an earlier build left stays unread until Delete All Data clears the App Group.
/// - `"app.ratingPromptDismissals"`：收尾弹层 15 分钟保留期内的「已关掉」记忆。
/// - `"insights.historyCheckedVersions"`（`AppCoreConstants.Reports.historyCheckedDefaultsKey`）：「查过历史报告的版本」记号；
///   导入时 `BackupImport` 把它清掉，下次补齐按导入的库再查一次。
/// - `"pipeline.followUpsDone"` (`AppCoreConstants.Pipeline.followUpsDoneDefaultsKey`, 29 October 2026): the last cycle whose
///   post-settlement steps ran on this device. Without it, the first trigger after an import runs those steps once for the latest
///   imported cycle; they are idempotent.
/// - `"weeklyJobs.lastWeek.<作业>"`：周任务运行器的调度记号；作业自身按状态幂等（生命周期的 `lastAnalyzedWeek`、校准的
///   `lastRunAt`），不带只会让作业在下一次结算后重新判一次到期。写回了对应状态时反而要**清掉**本地的记号（见「写回」）。
/// - `"weeklyJobs.eventPrune.examinedBefore"` (`AppCoreConstants.WeeklyJobs.eventPruneExaminedBeforeKey`, 9 November 2026): how
///   far this device's prune of superseded event rows got. An import may bring older rows, so `BackupImport` removes it, with the
///   prune job's week, and the next settlement's prune examines every cycle.
/// - `"scene.reloadBudget"`、`"scene.heartRateBaseline"`、`"scene.activityRecognition"`、`"scene.degradationLedger"`、
///   `"widget.ageLineUntil"`：组件刷新预算、当日 HR_base 缓存、日内识别状态、降级去重账本、年龄行显示到期——当日缓存或瞬时态，
///   新设备第一次刷新就重建。`"scene.widgetLastReload"` (30 October 2026, `WidgetReloadRecord`): the snapshot this device's widget
///   was last reloaded with; without it the next refresh reloads once. `"widget.freshPicture"` (1 November 2026, WG-1,
///   `WidgetCore.FreshPictureMark`): the cycle this device's widget drew last, for Smart Stack relevance; without it the next
///   new cycle opens no fresh-picture window.
/// - `"widget.tap"` (25 December 2026, `WidgetCore.WidgetTap`): the last touch this device's drawn widget answered, whose words stand
///   for ten seconds, and how many it has answered, up to three; without it "Tap for more" shows again until three are.
/// - `"widget.drawnFigure.prototype"`, `"widget.drawnFigure.motionTest"` (18 November 2026, the Internal and Beta builds' widget
///   only: `DrawnFigureBreadcrumb` in the widget's drawn-figure prototype): what that widget last drew on this device, a
///   diagnostic breadcrumb.
/// - `"action.triggerCalibration"`（`TriggerCalibrationState`，阶段 4b Task 16）：可重建——它就是 `actionTriggerCalibration` 事件
///   （事件表进备份）里那一次校准的结果；状态键没有时 `ActionService` 在下一次结算照这个首个打分日的事件恢复，不重算、不再落
///  （收口闸，裁定 R-A25）。带进备份反而多一份可能与事件不一致的副本。
/// - `"action.weeklyCache"`（`WeeklyActionDecision`）：本周周候选的缓存，只在 HealthKit 读失败时回退、且只认同一周；周冷却与措辞轮换
///   读的是已送出的周报（事件表）。
/// - Keychain 里的 WHOOP 凭据与令牌不在 App Group，也绝不进备份（`AfterFirstUnlockThisDeviceOnly`，新设备重新连接）。
///
/// # 导出
///
/// 读 App Group 里的**原样字节**；本 app 读它时自己也解不开的（`load` 会退回默认）按没有，不把坏字节带进备份。种子规整成十进制串。
///
/// # 写回（导入：`VitalsStore.importEnvelope` 成功之后）
///
/// 导入是恢复：备份里带了、且解得开的项按备份写回；缺项、解不开的项不动本地；与本地相同的不写。唯一的例外是实验生命周期——
/// 本地与备份是**同一场实验**（`startedAt` 相同且非 nil）而本地已推进到更晚的周（`lastAnalyzedWeek` 更大）时保留本地：同一台设备
/// 导入更早的备份不该把已定案的因子退回随机化（与实验单元「旧备份不退回已定稿的结局」同一原则）。精神预报参数没有能判同源的标记，
/// 一律按备份写回：换机恢复（主场景）时本地多半还是初值，同机导入旧备份的代价是参数退回备份时的值、下一次校准从那里接着走。
/// 档案项同样按备份写回（设置页看得见、改得了）。
///
/// 写回了生命周期或精神预报状态时，清掉对应周任务的调度记号：本地记号可能是本周（新装机上已经空跑过一次），不清的话要等下周
///（精神预报等满 4 周）才按恢复的状态推进；作业按自身状态幂等，提前判一次不会多计一票、也不会多挪一格。
///
/// 写回之后组合根的事（`AppEnvironment.importEncryptedBackup`）：`requiresEngineRebuild` 时重读设置并重建引擎一侧，然后
/// `ImportReplay` 整段重放。
public enum AppStateBackup {
    private static let logger = Logger(subsystem: "com.longroad.app", category: "backup")

    // MARK: - 导出

    /// 读 App Group 里要进备份的键（见类型注释「进备份」）。
    public static func capture(from defaults: SharedDefaults) -> ExportEnvelope.AppState {
        ExportEnvelope.AppState(
            engineSeed: storedSeed(in: defaults).map { String($0) },
            profileSettings: storedBytes(defaults, key: ProfileSettings.defaultsKey, decode: decodeProfileSettings),
            preferences: storedBytes(defaults, key: AppCoreConstants.Settings.preferencesDefaultsKey, decode: decodePreferences),
            experimentLifecycle: storedBytes(
                defaults, key: AppCoreConstants.ExperimentData.lifecycleDefaultsKey, decode: decodeLifecycle
            ),
            forecastCalibration: storedBytes(
                defaults, key: AppCoreConstants.ForecastCalibration.defaultsKey, decode: decodeForecast
            ),
            notificationReadiness: storedBytes(
                defaults, key: AppCoreConstants.Notification.readinessDefaultsKey, decode: decodeReadiness
            )
        )
    }

    // MARK: - 写回

    /// 把备份的 App Group 段写回（见类型注释「写回」）。只在表导入成功之后调。
    public static func restore(_ state: ExportEnvelope.AppState, into defaults: SharedDefaults) -> AppStateRestore {
        let result = AppStateRestore(
            engineSeed: restoreSeed(state.engineSeed, into: defaults),
            profileSettings: restoreProfileSettings(state.profileSettings, into: defaults),
            preferences: restorePreferences(state.preferences, into: defaults),
            experimentLifecycle: restoreLifecycle(state.experimentLifecycle, into: defaults),
            forecastCalibration: restoreForecast(state.forecastCalibration, into: defaults),
            notificationReadiness: restoreReadiness(state.notificationReadiness, into: defaults)
        )
        if result.experimentLifecycle == .restored {
            defaults.defaults.removeObject(forKey: WeeklyJobRunner.key(ExperimentAnalysisJob.jobID))
        }
        if result.forecastCalibration == .restored {
            defaults.defaults.removeObject(forKey: WeeklyJobRunner.key(ForecastCalibrationJob.jobID))
        }
        return result
    }

    /// 偏好的合并：六项取备份，引导完成与通知授权选择两项留本地（类型注释「进备份」）。
    static func mergedPreferences(local: AppPreferences, backup: AppPreferences) -> AppPreferences {
        var merged = local
        merged.hidesAgeLine = backup.hidesAgeLine
        merged.selfRatingEnabled = backup.selfRatingEnabled
        merged.defersAcuteAlertsToWhoop = backup.defersAcuteAlertsToWhoop
        merged.rhythmOverrides = backup.rhythmOverrides
        merged.experimentEnabled = backup.experimentEnabled
        merged.bodyAgeOptOut = backup.bodyAgeOptOut
        merged.figureFamily = backup.figureFamily
        return merged
    }

    /// 同一场实验（起点相同且非 nil）而本地推进得更远：保留本地（类型注释「写回」）。
    static func localSupersedes(local: ExperimentLifecycleState, backup: ExperimentLifecycleState) -> Bool {
        guard let started = local.startedAt, started == backup.startedAt else { return false }
        return (local.lastAnalyzedWeek ?? .min) > (backup.lastAnalyzedWeek ?? .min)
    }

    // MARK: - 私有：逐项写回

    private static func restoreSeed(_ value: String?, into defaults: SharedDefaults) -> AppStateRestore.Outcome {
        guard let value else { return .absent }
        guard let seed = UInt64(value) else {
            logger.error("备份里的引擎种子不是 UInt64，本地种子不动")
            return .invalid
        }
        if storedSeed(in: defaults) == seed { return .unchanged }
        // 与 `EngineSeed.loadOrCreate` 同一存法：十进制字符串。
        defaults.defaults.set(String(seed), forKey: EngineSeed.defaultsKey)
        return .restored
    }

    private static func restoreProfileSettings(_ data: Data?, into defaults: SharedDefaults) -> AppStateRestore.Outcome {
        guard let backup = decoded(data, label: "档案项", decode: decodeProfileSettings) else {
            return data == nil ? .absent : .invalid
        }
        guard backup != ProfileSettings.load(from: defaults.defaults) else { return .unchanged }
        backup.save(to: defaults.defaults)
        return .restored
    }

    private static func restorePreferences(_ data: Data?, into defaults: SharedDefaults) -> AppStateRestore.Outcome {
        guard let backup = decoded(data, label: "偏好", decode: decodePreferences) else {
            return data == nil ? .absent : .invalid
        }
        let local = AppPreferences.load(from: defaults)
        let merged = mergedPreferences(local: local, backup: backup)
        guard merged != local else { return .unchanged }
        merged.save(to: defaults)
        return .restored
    }

    private static func restoreLifecycle(_ data: Data?, into defaults: SharedDefaults) -> AppStateRestore.Outcome {
        guard let backup = decoded(data, label: "实验生命周期", decode: decodeLifecycle) else {
            return data == nil ? .absent : .invalid
        }
        let local = ExperimentLifecycleState.load(from: defaults)
        guard backup != local else { return .unchanged }
        if localSupersedes(local: local, backup: backup) {
            logger.notice("备份的实验生命周期与本地是同一场实验、本地更新：保留本地")
            return .keptLocal
        }
        do {
            try backup.save(to: defaults)
        } catch {
            logger.error("实验生命周期写回失败，本地不动：\(String(describing: error), privacy: .public)")
            return .invalid
        }
        return .restored
    }

    private static func restoreForecast(_ data: Data?, into defaults: SharedDefaults) -> AppStateRestore.Outcome {
        guard let backup = decoded(data, label: "精神预报个人参数", decode: decodeForecast) else {
            return data == nil ? .absent : .invalid
        }
        guard backup != ForecastCalibrationState.load(from: defaults) else { return .unchanged }
        do {
            try backup.save(to: defaults)
        } catch {
            logger.error("精神预报个人参数写回失败，本地不动：\(String(describing: error), privacy: .public)")
            return .invalid
        }
        return .restored
    }

    private static func restoreReadiness(_ data: Data?, into defaults: SharedDefaults) -> AppStateRestore.Outcome {
        guard let backup = decoded(data, label: "通知层开关", decode: decodeReadiness) else {
            return data == nil ? .absent : .invalid
        }
        guard backup != NotificationReadiness.load(from: defaults) else { return .unchanged }
        NotificationReadiness.save(backup, to: defaults)
        return .restored
    }

    // MARK: - 私有：读与解码（与各类型自己的 `load` 同一口径）

    /// App Group 里现存的种子；没有或解析不出 `UInt64` 为 nil（`EngineSeed.loadOrCreate` 此时会重新生成）。
    private static func storedSeed(in defaults: SharedDefaults) -> UInt64? {
        defaults.defaults.string(forKey: EngineSeed.defaultsKey).flatMap { UInt64($0) }
    }

    /// App Group 里这个键的原样字节；解不开（本 app 读它时同样退回默认）按没有，不把坏字节带进备份。
    private static func storedBytes<Value>(
        _ defaults: SharedDefaults, key: String, decode: (Data) throws -> Value
    ) -> Data? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            _ = try decode(data)
            return data
        } catch {
            logger.error("App Group 的 \(key, privacy: .public) 解不开，不进备份：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 备份里的一项解成值；nil 或解不开返回 nil（解不开记日志）。
    private static func decoded<Value>(_ data: Data?, label: String, decode: (Data) throws -> Value) -> Value? {
        guard let data else { return nil }
        do {
            return try decode(data)
        } catch {
            logger.error("备份里的\(label, privacy: .public)解不开，本地不动：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    private static func decodeProfileSettings(_ data: Data) throws -> ProfileSettings {
        try JSONDecoder().decode(ProfileSettings.self, from: data)
    }

    private static func decodePreferences(_ data: Data) throws -> AppPreferences {
        try JSONDecoder().decode(AppPreferences.self, from: data)
    }

    private static func decodeLifecycle(_ data: Data) throws -> ExperimentLifecycleState {
        try ExperimentCodec.decode(ExperimentLifecycleState.self, from: data)
    }

    private static func decodeForecast(_ data: Data) throws -> ForecastCalibrationState {
        try CanonicalJSON.decode(ForecastCalibrationState.self, from: data)
    }

    /// 与 `NotificationReadiness.load` 同一口径：层名数组，认不出的层名忽略。
    private static func decodeReadiness(_ data: Data) throws -> Set<NotificationLayer> {
        Set(try JSONDecoder().decode([String].self, from: data).compactMap(NotificationLayer.init(rawValue:)))
    }
}
