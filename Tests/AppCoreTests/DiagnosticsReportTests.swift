import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 5 C 线：脱敏诊断报告。一个装满健康数值、周期号、睡眠号、WHOOP 用户号、令牌与钟点的夹具库（外加回填游标、闸的时刻、
/// MetricKit 的调用栈与终止原因）出报告，逐一扫描输出：一个都不出现，且 `DiagnosticsRedactor` 一处都没替换（白名单本身就是干净的）。
/// 串行：SwiftData 内存容器并发创建会段错误。
@Suite("脱敏诊断报告", .serialized)
struct DiagnosticsReportTests {

    // MARK: - 夹具里的敏感内容

    static let cycleID = "8391027455"
    static let sleepID = "5F3C2A1E-9B8D-4C7E-A6F5-1B2C3D4E5F60"
    static let whoopUser = "whoop-user-8675309"
    static let token = "eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiI4Njc1MzA5In0.c2lnbmF0dXJlLXNlY3JldA"
    static let cursor = "cursor-8391027455-SECRETPAGE"
    /// 健康数值（RHR、HRV、SpO2、皮温、步数、微生命、strain）与一天里的钟点。
    static let healthValues = ["52.3", "61.8", "96.4", "33.27", "12345", "3.14159", "14.62"]
    static let clockTimes = ["07:31", "23:48"]

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    /// 2026-09-24 07:31:12 UTC。
    private let now = Date(timeIntervalSince1970: 1_790_235_072)

    private func fixtureStore() async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let fetchedAt = now
        let start = now.addingTimeInterval(-8 * 3_600)
        _ = try await store.ingest(cycle: CycleRecord(
            cycleID: CycleID(Self.cycleID), start: start, end: nil, timezoneOffset: 0, strain: 14.62, scoreState: .scored, updatedAt: now
        ), fetchedAt: fetchedAt)
        _ = try await store.ingest(sleep: SleepRecord(
            sleepID: SleepID(Self.sleepID), start: start, end: now, timezoneOffset: 0, isNap: false, scoreState: .scored,
            totalSleepTime: 26_400, remTime: 6_600, slowWaveTime: 5_400, awakeTime: 1_800, respiratoryRate: 14.2,
            sleepNeeded: 28_800, updatedAt: now
        ), fetchedAt: fetchedAt)
        _ = try await store.ingest(recovery: RecoveryRecord(
            cycleID: CycleID(Self.cycleID), sleepID: SleepID(Self.sleepID), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52.3, hrvRMSSD: 61.8, spo2Percentage: 96.4, skinTempCelsius: 33.27, updatedAt: now
        ), fetchedAt: fetchedAt)
        let engineRun = #"{"cycleID":"\#(Self.cycleID)","restingHeartRate":52.3,"lnRMSSD":61.8,"steps":12345,"microlives":3.14159}"#
        let finding = #"{"dayIndex":4,"layer":"longTerm","longTerm":{"key":"sleepRHR","cumulativeChange":52.3}}"#
        let settlement = try JSONEncoder().encode(SettlementEvent(trigger: "foreground", outcome: "settled"))
        let reason = "周期 \(Self.cycleID) 的 recovery 指向睡眠 \(Self.sleepID)，\(Self.whoopUser) 令牌 Bearer \(Self.token)，52.3 bpm at 07:31"
        try await store.appendEvents([
            (cycleID: Self.cycleID, kind: "engineRun", detail: Data(engineRun.utf8), at: now),
            (cycleID: Self.cycleID, kind: "engineRun", detail: Data(engineRun.utf8), at: now),
            (cycleID: Self.cycleID, kind: "finding", detail: Data(finding.utf8), at: now),
            (cycleID: Self.cycleID, kind: SettlementCoordinator.settlementEventKind, detail: settlement, at: now),
            (cycleID: Self.cycleID, kind: SettlementCoordinator.settlementEventKind, detail: Data("坏的 52.3".utf8), at: now),
            (cycleID: Self.cycleID, kind: "weird kind \(Self.whoopUser)", detail: Data(Self.token.utf8), at: now),
        ])
        try await store.recordDegradation(
            cycleID: CycleID(Self.cycleID), key: SettlementDegradation.recoverySleepMismatch, reason: reason, at: now
        )
        try await store.recordDegradation(
            cycleID: CycleID(Self.cycleID), key: SettlementDegradation.recoverySleepMismatch, reason: reason, at: now
        )
        try await store.recordDegradation(cycleID: CycleID(Self.cycleID), key: "lnRMSSD.missing", reason: "61.8 ms", at: now)
        // 阶段 7 Task 34（R-P7-I4）：生殖健康门控的降级不进诊断——不数 key，`degraded` 的计数也扣掉（仍是 3）。
        try await store.recordDegradation(
            cycleID: CycleID(Self.cycleID), key: Degradation.menstrualGatedByStatusKey, reason: "pregnancy", at: now
        )
        return store
    }

    private func sensitiveBackfill() -> BackfillProgress {
        var progress = BackfillProgress(window: now.addingTimeInterval(-90 * 86_400)..<now, startedAt: now)
        progress.phase = .whoop
        progress.sleeps.pages = 3
        progress.sleeps.records = 75
        progress.sleeps.nextToken = Self.cursor
        progress.requestsUsed = 4
        progress.issue = .whoopRateLimited
        progress.issueDetail = "rateLimited Bearer \(Self.token) \(Self.whoopUser)"
        progress.replayedUpTo = Self.cycleID
        progress.pausedUntil = now.addingTimeInterval(120)
        // 有限历史（iOS 27，裁定 R-P7-I17）：界只写到日，钟点不出现。
        progress.authorizedHistorySince = now.addingTimeInterval(-30 * 86_400)
        progress.dailiesBeforeAuthorizedHistory = 12
        return progress
    }

    private func sensitiveTraffic() -> WhoopTrafficState {
        var state = WhoopTrafficState()
        state.gateUntil = now.addingTimeInterval(600)
        state.gateReason = .rateLimited
        state.consecutiveFailures = 2
        state.lastPollAt = now
        state.rateLimitedResponses = 3
        state.rateLimitedDays = ["2026-09-23", "2026-09-24"]
        state.lastRemaining = 0
        state.limitPolicy = "100;window=60, 10000;window=86400, \(Self.whoopUser)"
        return state
    }

    /// MetricKit 诊断载荷：调用栈里有二进制 UUID 与地址，终止原因与内存区域信息是自由文本。
    static let diagnosticPayload = Data(#"""
    {"timeStampBegin":"2026-09-24 07:31:00","timeStampEnd":"2026-09-24 07:31:00",
     "crashDiagnostics":[{"version":"1.0.0","diagnosticMetaData":{"appVersion":"1.0","appBuildVersion":"42","exceptionType":1,"signal":11,
       "exceptionCode":0,"osVersion":"iPhone OS 26.0 (23A341)","deviceType":"iPhone18,1","terminationReason":"Namespace SIGNAL, Code 0xb",
       "virtualMemoryRegionInfo":"0x0000000102a0c000 is not in any region"},
       "callStackTree":{"callStacks":[{"threadAttributed":true,"callStackRootFrames":[{"binaryUUID":"5F3C2A1E-9B8D-4C7E-A6F5-1B2C3D4E5F60",
       "offsetIntoBinaryTextSegment":123456789,"binaryName":"Longroad","address":4339073024}]}]}}],
     "hangDiagnostics":[{"diagnosticMetaData":{"hangDuration":"3 sec","appVersion":"1.0","appBuildVersion":"42"}}]}
    """#.utf8)

    static let metricPayload = Data(#"""
    {"appVersion":"1.0","timeStampBegin":"2026-09-23 00:00:00","timeStampEnd":"2026-09-23 23:59:00",
     "metaData":{"appBuildVersion":"42","deviceType":"iPhone18,1","osVersion":"iPhone OS 26.0 (23A341)"},
     "applicationExitMetrics":{"foregroundExitData":{"cumulativeNormalAppExitCount":4,"cumulativeMemoryResourceLimitExitCount":1},
       "backgroundExitData":{"cumulativeNormalAppExitCount":9,"cumulativeBackgroundTaskAssertionTimeoutExitCount":2,"cumulativeSuspendedWithLockedFileExitCount":1}},
     "applicationResponsivenessMetrics":{"histogrammedAppHangTime":{"histogramNumBuckets":2,
       "histogramValue":{"0":{"bucketCount":5,"bucketStart":"0 ms","bucketEnd":"100 ms"},"1":{"bucketCount":2,"bucketStart":"100 ms","bucketEnd":"400 ms"}}}},
     "cpuMetrics":{"cumulativeCPUTime":"52.3 sec"},
     "longroadEnergy":{"cpuSeconds":52.3,"gpuSeconds":12,"foregroundSeconds":1800,"backgroundSeconds":95.5,
       "peakMemoryMegabytes":182.4,"logicalWritesMegabytes":12.6,
       "signposts":[{"name":"foregroundSettle","count":6,"cpuSeconds":3.2},{"name":"backgroundRefresh","count":2},
         {"name":"/Users/someone/secret path","count":1,"cpuSeconds":9}]}}
    """#.utf8)

    private func report(archive: DiagnosticsArchive?, defaults: SharedDefaults) async throws -> String {
        let store = try await fixtureStore()
        var budget = WhoopRequestBudget(on: now, calendar: calendar)
        budget.requests = 7
        UserDefaultsRequestBudgetStore(defaults: defaults.defaults).save(budget)
        // Two grants (research BG-1), at 06:31:12 and 07:31:12: the first 17 minutes after the requested earliest begin date, done
        // in 4.2 s with the late fill and the weekly jobs skipped; the second expired after 29.6 s and never ended. Their clock
        // times must not show: the report gives a run's day and durations only.
        let first = now.addingTimeInterval(-3_600)
        BackgroundRefreshStats.recordRequest(in: defaults, earliestBeginDate: first.addingTimeInterval(-17 * 60))
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: first, calendar: calendar)
        BackgroundRefreshStats.recordFinish(
            in: defaults, startedAt: first, at: first.addingTimeInterval(4.2),
            result: BackgroundRefreshResult(ending: .succeeded, skipped: [.lateFill, .weeklyJobs]), calendar: calendar
        )
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: now, calendar: calendar)
        BackgroundRefreshStats.recordExpiration(in: defaults, startedAt: now, at: now.addingTimeInterval(29.6), calendar: calendar)
        // Observer deliveries: two sleep, three step deliveries, and one under a type that is no identifier (with a clock time).
        for identifier in ["sleepAnalysis", "sleepAnalysis", "stepCount", "stepCount", "stepCount", "07:31 \(Self.whoopUser)"] {
            ObserverDeliveryCounts.record(identifier, in: defaults, at: now, calendar: calendar)
        }
        var pipeline = PipelineGateStatistics()
        pipeline.generationsIssued = 2
        pipeline.handoverWaits = 1
        let inputs = await DiagnosticsCollector.collect(
            store: store, defaults: defaults,
            environment: DiagnosticsEnvironment(appVersion: "1.0", buildNumber: "42", deviceModel: "iPhone18,1", osVersion: "iOS 26.0"),
            traffic: sensitiveTraffic(), backfill: sensitiveBackfill(), pipeline: pipeline, archive: archive,
            healthSources: sensitiveHealthSources(), now: now, calendar: calendar
        )
        return DiagnosticsReportBuilder.markdown(inputs)
    }

    /// 实地核对 1 的来源诊断：两行正常（已脱敏）；一行的来源写法是没脱敏的设备来源（带睡眠号那样的 UUID）、一行型号里塞了钟点——
    /// 报告只认脱敏写法（别的归 `(other)`），型号过 `safe`。
    private func sensitiveHealthSources() -> [HealthSourceReportRow] {
        [
            HealthSourceReportRow(
                quantity: .heartRate, source: SourceAllowlist.redactedBundle("com.apple.health.\(Self.sleepID)"), category: .appleWatch,
                isAllowed: true, productType: "Watch7,5", deviceModel: "Watch", daysWithSamples: 3
            ),
            HealthSourceReportRow(
                quantity: .walkingSpeed, source: SourceAllowlist.redactedBundle("com.example.fitness"), category: .other,
                isAllowed: false, productType: nil, deviceModel: nil, daysWithSamples: nil
            ),
            HealthSourceReportRow(
                quantity: .stepCount, source: "com.apple.health.\(Self.sleepID)", category: .iPhone,
                isAllowed: true, productType: "iPhone17,1 07:31", deviceModel: "iPhone", daysWithSamples: 7
            ),
        ]
    }

    private func withDefaults<T>(_ body: (SharedDefaults) async throws -> T) async throws -> T {
        let suite = "DiagnosticsReportTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        return try await body(SharedDefaults(defaults))
    }

    private func withArchive<T>(_ body: (DiagnosticsArchive) async throws -> T) async throws -> T {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("diagnostics-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let archive = try DiagnosticsArchive.prepare(inContainer: directory)
        try archive.store(Self.metricPayload, kind: .metric, receivedAt: now.addingTimeInterval(-86_400))
        try archive.store(Self.diagnosticPayload, kind: .diagnostic, receivedAt: now)
        return try await body(archive)
    }

    // MARK: - 用例

    @Test("夹具库里的健康数值、周期号、睡眠号、WHOOP 用户号、令牌、回填游标、钟点、调用栈地址与终止原因一个都不出现；纵深防御一处都没替换")
    func nothingSensitiveLeaks() async throws {
        let text = try await withDefaults { defaults in try await withArchive { try await report(archive: $0, defaults: defaults) } }
        let sensitive = [Self.cycleID, Self.sleepID, Self.sleepID.lowercased(), Self.whoopUser, "8675309", "eyJhbGci", "c2lnbmF0dXJl",
                         Self.cursor, "SECRETPAGE", "0x0000000102a0c000", "0xb", "Namespace", "123456789", "4339073024", "3 sec",
                         "52.3 sec", "Bearer"]
            + Self.healthValues + Self.clockTimes
        for fragment in sensitive {
            #expect(!text.contains(fragment), "报告里出现了「\(fragment)」")
        }
        #expect(text.matches(of: /\d{1,2}:\d{2}/).isEmpty, "报告里不该有钟点")
        #expect(text.matches(of: /\d{7,}/).isEmpty, "报告里不该有 7 位以上的数字串")
        #expect(text.hasSuffix("Redactions applied: 0\n"), "白名单本身干净：纵深防御不该替换任何东西")
        #expect(DiagnosticsRedactor.redact(text).redactions == 0)
    }

    @Test("报告的内容：事件按 kind 计数（怪 kind 归 (other)）、降级 key 直方图、结算（触发, 结果）、WHOOP 预算与闸、回填页数、后台刷新、代际闸、MetricKit 摘要")
    func reportContents() async throws {
        let text = try await withDefaults { defaults in try await withArchive { try await report(archive: $0, defaults: defaults) } }
        #expect(text.contains("| engineRun | 2 |"))
        #expect(text.contains("| finding | 1 |"))
        #expect(text.contains("| degraded | 3 |"))
        #expect(text.contains("| (other) | 1 |"))
        #expect(text.contains("| recovery.sleepMismatch | 2 |"))
        #expect(text.contains("| lnRMSSD.missing | 1 |"))
        #expect(!text.contains(Degradation.menstrualGatedByStatusKey) && !text.contains("pregnancy"), "生殖健康门控不进诊断")
        #expect(text.contains("| foreground | settled | 1 |"))
        #expect(text.contains("| undecodable | undecodable | 1 |"))
        #expect(text.contains("- Today (2026-09-24): 7 of 12 budgeted requests, recovery refetches 0"))
        #expect(text.contains("- Backoff gate: closed (rateLimited), consecutive failures: 2"))
        #expect(text.contains("- 429 responses: 3 on 2 days (last on 2026-09-24)"))
        #expect(text.contains("limit policy: 100;window=60, 10000;window=86400"))
        #expect(text.contains("| sleeps | 3 | 75 | no | no |"))
        #expect(text.contains("failed 0, before authorized history 12"))
        #expect(text.contains("- Health history: limited, readable from 2026-08-25"))
        #expect(text.contains("last issue: whoopRateLimited"))
        #expect(text.contains("- Runs: 2, succeeded: 1, failed: 0, unfinished (expired or killed): 1"))
        #expect(text.contains("- Expired (the system's expiration handler): 1"))
        #expect(text.contains("- Kept runs: 2 (at most 50), expired: 1, short of time: 1"))
        #expect(text.contains(
            "- Time used: median 4.2 s, longest 4.2 s; after the requested start: median 47.0 min, longest 77.0 min"
        ))
        #expect(text.contains("| lateFill | 1 | 0 |") && text.contains("| weeklyJobs | 1 | 0 |"))
        #expect(text.contains("| 2026-09-24 | 77.0 min | - | unfinished | 30 s | - | - |"))
        #expect(text.contains("| 2026-09-24 | 17.0 min | 4.2 s | succeeded | - | lateFill, weeklyJobs | - |"))
        let unfinishedRow = try #require(text.range(of: "| unfinished |"))
        let succeededRow = try #require(text.range(of: "| succeeded |"))
        #expect(unfinishedRow.lowerBound < succeededRow.lowerBound, "the latest runs, newest first")
        #expect(text.contains("## HealthKit observer deliveries (last 14 days)"))
        #expect(text.contains("| (other) | 1 | 1 | 1 |"))
        #expect(text.contains("| sleepAnalysis | 1 | 2 | 2 |"))
        #expect(text.contains("| stepCount | 1 | 3 | 3 |"))
        #expect(text.contains("- Generations issued: 2, handover waits: 1"))
        #expect(text.contains("MetricKit (latest 2 of 2 stored)"))
        #expect(text.contains("| 2026-09-24 | diagnostic | 1.0 42 | 1 (exc 1; sig 11) | 1 | 0 | 0 | 0 | 0 / 0 | 0 |"))
        #expect(text.contains("| 2026-09-23 | metric | 1.0 42 | 0 | 0 | 0 | 0 | 0 | 1 / 3 | 7 |"))
        #expect(text.contains("Energy (from metric payloads):"))
        #expect(text.contains("| 2026-09-23 | 52 s | 12 s | 30.0 min | 96 s | 182 MB | 13 MB |"))
        #expect(text.contains("| backgroundRefresh | 2 | - |"))
        #expect(text.contains("| foregroundSettle | 6 | 3.2 s |"))
        #expect(!text.contains("secret path"), "名字不像代码标识的 signpost 丢掉")
        #expect(text.contains("- Device: iPhone18,1, iOS 26.0"))
        #expect(text.contains("ModelEngine \(ModelEngine.version)"))
        #expect(text.contains("| heartRate | com.apple.health.(device) | appleWatch | yes | Watch7,5 | Watch | 3 |"))
        #expect(text.contains("| walkingSpeed | (third-party app) | other | no | - | - | - |"))
        #expect(text.contains("| stepCount | (other) | iPhone | yes |"))
    }

    @Test("后台刷新计数：开始与成败分记，没记成败的算 unfinished；解不开按初值。Since BG-1 the grant, the expiration and the end name their run by its start, in any order, each counted once")
    func backgroundRefreshStats() async throws {
        try await withDefaults { defaults in
            #expect(BackgroundRefreshStats.load(from: defaults) == BackgroundRefreshStats())
            BackgroundRefreshStats.recordGrant(in: defaults, startedAt: now, calendar: calendar)
            BackgroundRefreshStats.recordFinish(
                in: defaults, startedAt: now, at: now.addingTimeInterval(2), result: BackgroundRefreshResult(ending: .gateClosed),
                calendar: calendar
            )
            BackgroundRefreshStats.recordGrant(in: defaults, startedAt: now, calendar: calendar)
            // The next day's run: the expiration handler comes before the grant is recorded (a cold launch still building) and
            // opens the run; the grant and a second expiration then change nothing.
            let next = now.addingTimeInterval(86_400)
            BackgroundRefreshStats.recordExpiration(in: defaults, startedAt: next, at: next.addingTimeInterval(30), calendar: calendar)
            BackgroundRefreshStats.recordGrant(in: defaults, startedAt: next, calendar: calendar)
            BackgroundRefreshStats.recordExpiration(in: defaults, startedAt: next, at: next.addingTimeInterval(31), calendar: calendar)
            var stats = BackgroundRefreshStats.load(from: defaults)
            #expect(stats.runs == 2 && stats.failed == 1 && stats.succeeded == 0 && stats.unfinished == 1 && stats.expired == 1)
            #expect(stats.lastRunDay == "2026-09-25")
            #expect(stats.recent.map(\.ending) == ["gateClosed", nil])
            #expect(stats.recent.map(\.day) == ["2026-09-24", "2026-09-25"])
            #expect(stats.recent.last?.expiredAfter == 30)
            // The cancelled work ends after the expiration: its end is recorded, once.
            BackgroundRefreshStats.recordFinish(
                in: defaults, startedAt: next, at: next.addingTimeInterval(32),
                result: BackgroundRefreshResult(ending: .outOfTime, pastLimit: [.settlement]), calendar: calendar
            )
            BackgroundRefreshStats.recordFinish(
                in: defaults, startedAt: next, at: next.addingTimeInterval(40), result: BackgroundRefreshResult(ending: .succeeded),
                calendar: calendar
            )
            stats = BackgroundRefreshStats.load(from: defaults)
            #expect(stats.failed == 2 && stats.succeeded == 0 && stats.unfinished == 0 && stats.expired == 1)
            #expect(stats.recent.last?.ending == "outOfTime" && stats.recent.last?.secondsUsed == 32)
            #expect(stats.recent.last?.pastLimit == ["settlement"] && stats.recent.last?.skipped == [])
            defaults.defaults.set(Data("坏".utf8), forKey: AppCoreConstants.Diagnostics.backgroundRefreshStatsKey)
            #expect(BackgroundRefreshStats.load(from: defaults) == BackgroundRefreshStats())
        }
    }

    @Test("Public build (includesWhoop false): no WHOOP requests section; the build with WHOOP keeps it")
    func publicBuildReportHasNoWhoopSection() {
        var inputs = DiagnosticsInputs(
            environment: DiagnosticsEnvironment(appVersion: "1.0.0", buildNumber: "42", deviceModel: "iPhone18,1", osVersion: "iOS 26.0"),
            generatedOn: "2026-09-24", versions: [:], schemaVersion: "4.0.0"
        )
        #expect(DiagnosticsReportBuilder.markdown(inputs).contains("WHOOP requests"))
        inputs.includesWhoop = false
        let text = DiagnosticsReportBuilder.markdown(inputs)
        #expect(!text.localizedCaseInsensitiveContains("whoop"), "\(text)")
        #expect(text.contains("First-launch backfill"), "the other sections stay")
    }

    @Test("The moving widgets: what became of each one's last timeline, by the day it was made on; none says None")
    func movingWidgets() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let made: Date = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 23, minute: 41)))
        var inputs = DiagnosticsInputs(
            environment: DiagnosticsEnvironment(appVersion: "1.0.0", buildNumber: "3000", deviceModel: "iPhone18,1", osVersion: "iOS 27.2"),
            generatedOn: "2026-12-30", versions: [:], schemaVersion: "8.0.0"
        )
        #expect(DiagnosticsReportBuilder.markdown(inputs).contains("## Moving widgets (the last timeline of each)\n\n- None\n"))
        func row(_ size: String, weight: String, drawn: Int, still: String?) -> MovingWidgetReportRow {
            MovingWidgetReportRow(
                widget: "com.longroad.app.widget.drawn-prototype." + size, build: "3000.1", made: made, calendar: calendar, weight: weight,
                entries: 13, drawn: drawn, isDrawnWhole: drawn == 13, texts: 1_064, still: still
            )
        }
        inputs.movingWidgets = [row("medium", weight: "still ground", drawn: 4, still: "2 fonts missing"), row("small", weight: "whole", drawn: 13, still: nil)]
        let text = DiagnosticsReportBuilder.markdown(inputs)
        let kind = "com.longroad.app.widget.drawn-prototype"
        #expect(text.contains("| \(kind).medium | 3000.1 | 2026-12-30 | still ground | 13 | 4 | no | 1064 | 2 fonts missing |"))
        #expect(text.contains("| \(kind).small | 3000.1 | 2026-12-30 | whole | 13 | 13 | yes | 1064 | moves |"))
        #expect(!text.contains("23:41"), "the day it was made on, never the time")
        #expect(text.hasSuffix("Redactions applied: 0\n"))
    }

    @Test("D10: failed settlements, as days per error type; none says None; a type name that is no identifier is (other)")
    func settlementFailures() {
        var inputs = DiagnosticsInputs(
            environment: DiagnosticsEnvironment(appVersion: "1.0.0", buildNumber: "42", deviceModel: "iPhone18,1", osVersion: "iOS 26.0"),
            generatedOn: "2026-09-24", versions: [:], schemaVersion: "5.0.0"
        )
        let none = DiagnosticsReportBuilder.markdown(inputs)
        #expect(none.contains("## Settlement failures (days per error type)\n\n- None"))
        inputs.settlementFailures = ["SwiftDataError": 2, "DecodingError": 1, "Wrapper<Int>": 1]
        let text = DiagnosticsReportBuilder.markdown(inputs)
        #expect(text.contains("| DecodingError | 1 |") && text.contains("| SwiftDataError | 2 |"))
        #expect(text.contains("| (other) | 1 |") && !text.contains("Wrapper<"))
    }

    @Test("代际闸计数：签发的代数、等交接、被取代的进入")
    func pipelineGateStatistics() async throws {
        let gate = PipelineGate(handoverTimeout: 5)
        let first = gate.issueGeneration()
        let pass = try #require(await gate.enter(generation: first))
        let second = gate.issueGeneration()
        #expect(await gate.enter(generation: first) == nil, "旧一代被取代")
        let waiting = Task { await gate.enter(generation: second) }
        try await Task.sleep(for: .milliseconds(50))
        gate.release(pass)
        let admitted = await waiting.value
        #expect(admitted != nil)
        let stats = await gate.statistics()
        #expect(stats.generationsIssued == 2 && stats.handoverWaits == 1 && stats.supersededEntries == 1 && stats.handoverTimeouts == 0)
    }

    // MARK: - Notifications sent (research PR-3, 1 November 2026)

    @Test("Notifications sent: counted per local month and kind from the stored notificationSent events, the latest 12 months; totals beside the replay budget; no time or cycle shown")
    func notificationsPerMonth() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let facts = NotificationFacts(
            layer: .acute, featureKey: "sleepRHR", worsening: true, consecutiveNights: 2, windowWeeks: nil, cause: nil, action: nil
        )
        func record(_ id: String, _ kind: NotificationKind, daysAgo: Double) -> NotificationRecord {
            NotificationRecord(
                id: id, kind: kind, cycleID: kind == .weekly ? nil : Self.cycleID, dayIndex: kind == .weekly ? nil : 4,
                deliverAt: now.addingTimeInterval(-daysAgo * 86_400), channel: .push, facts: facts
            )
        }
        // Now is 2026-09-24: two acute alerts in September, a weekly summary on 31 August, and fourteen more about a month
        // apart back to June 2025, so 16 months have one and the oldest four fall outside the 12 kept.
        var records = [
            record("acute.\(Self.cycleID)", .acuteInitial, daysAgo: 2), record("acute.e", .acuteEscalation, daysAgo: 1),
            record("weekly.1", .weekly, daysAgo: 24),
        ]
        records += (2...15).map { record("weekly.old\($0)", .weekly, daysAgo: Double($0) * 30.5) }
        try await store.appendEvents(try records.map { record in
            (cycleID: record.cycleID ?? "", kind: AppCoreConstants.Notification.sentEventKind,
             detail: try CanonicalJSON.encode(record), at: record.deliverAt)
        })
        try await store.appendEvent(
            cycleID: "", kind: AppCoreConstants.Notification.sentEventKind, detail: Data("not a record".utf8), at: now
        )

        let counts = NotificationMonthCounts.count(records, calendar: calendar)
        #expect(counts.months.count == 12, "the latest 12 months with any")
        #expect(counts.months["2026-09"] == [.acuteInitial: 1, .acuteEscalation: 1])
        #expect(counts.months["2026-08"] == [.weekly: 1] && counts.months["2025-10"] == [.weekly: 1])
        #expect(counts.months["2025-09"] == nil, "older than the 12 latest months with any")
        #expect(counts.total([.acuteInitial]) == 1)

        let text = try await withDefaults { defaults in
            let inputs = await DiagnosticsCollector.collect(
                store: store, defaults: defaults, environment: DiagnosticsEnvironment(
                    appVersion: "1.0", buildNumber: "42", deviceModel: "iPhone18,1", osVersion: "iOS 26.0"
                ), traffic: nil, backfill: nil, pipeline: nil, archive: nil, now: now, calendar: calendar
            )
            #expect(inputs.notificationMonths == counts, "the undecodable event is left out")
            return DiagnosticsReportBuilder.markdown(inputs)
        }
        #expect(text.contains("## Notifications sent (latest 12 months with any)"))
        #expect(text.contains("| month | acute first | acute escalation | weekly |"))
        #expect(text.contains("| 2026-09 | 1 | 1 | 0 |") && text.contains("| 2026-08 | 0 | 0 | 1 |"))
        #expect(text.contains("- Over these 12 months: acute alerts 1, notifications in all 13. Replay budget for a person"))
        #expect(!text.contains(Self.cycleID) && !text.contains("sleepRHR"), "no cycle or content")
        #expect(text.hasSuffix("Redactions applied: 0\n"))

        var empty = DiagnosticsInputs(environment: DiagnosticsEnvironment(
            appVersion: "1.0", buildNumber: "42", deviceModel: "iPhone18,1", osVersion: "iOS 26.0"
        ), generatedOn: "2026-09-24", versions: [:], schemaVersion: "4.0.0")
        #expect(DiagnosticsReportBuilder.markdown(empty).contains("- None sent"))
        empty.notificationMonths = nil
        #expect(DiagnosticsReportBuilder.markdown(empty).contains("Notifications sent (latest 12 months with any)\n\n- Not available"))
    }
}
