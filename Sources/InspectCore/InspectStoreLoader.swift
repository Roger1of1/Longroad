import Experiment
import Foundation
import Insights
import Ingestion
import ModelEngine
import SceneEngine
import Storage
import SwiftData
import VitalsCore

/// 把手机上拷下来的库读成 `InspectDataset`。
///
/// **原始拷贝一个字节都不动**：先把 `default.store` 与伴生文件整份拷进一个临时目录，只打开那份副本——SQLite 打开 WAL 库时
/// 会重建 `-shm`、可能 checkpoint `-wal`，直接开用户给的目录会改掉它。副本读完即删。
///
/// 打开方式（都只调 `VitalsStore` 的读方法）：
/// - 副本里的 schema 标记与当前 `VitalsSchema.schema.version` 相等、且 `-wal` 在 → `VitalsSchema.readOnlyContainer(at:)`
///   （`allowsSave: false`，与 widget 同一条只读路径）；它万一打不开，退回普通容器开同一份副本；
/// - 标记相等但没有 `-wal`（拷的时候没拷到）→ 普通容器 `VitalsSchema.container(at:)` 开副本：库是 WAL 模式（写在主文件头里），
///   SQLite 的只读连接建不出 `-wal` / `-shm`，只读容器必然 `SQLITE_CANTOPEN`（`InspectStoreLoaderTests` 实测）。
///   SQLite 只看主文件，最后一次 checkpoint 之后的写入丢失，报告头里提示；此时连 `-shm` 也不拷——没有 WAL 的 `-shm`
///   是过期的索引；
/// - 标记缺失或版本不等（手机上的 app 比这个仓库旧或新）→ 在**副本**上用 `VitalsSchema.container(at:)` 走一遍迁移再读，
///   报告头里写明。迁移只落在临时副本上。
public enum InspectStoreLoader {

    public enum LoadError: Error, Equatable, CustomStringConvertible {
        /// 给的路径不存在或不是目录。
        case notADirectory(String)
        /// 目录（以及它下面的 `VitalsStore/`）里都没有 `default.store`。
        case missingStoreFile(String)
        /// 命令行 `--settings` 点名的设置文件不存在（点名了就不退回默认，免得悄悄用错设置）。
        case missingSettingsFile(String)

        public var description: String {
            switch self {
            case .notADirectory(let path):
                "不是目录：\(path)"
            case .missingStoreFile(let path):
                "目录里没有 \(VitalsStoreLocation.storeFileName)（也没有 \(VitalsStoreLocation.storeDirectoryName)/\(VitalsStoreLocation.storeFileName)）：\(path)"
            case .missingSettingsFile(let path):
                "--settings 给的设置文件不存在：\(path)"
            }
        }
    }

    /// 读一个 store 目录（`default.store` 所在的目录；也接受它的上一级——`devicectl` 把 `VitalsStore` 目录整个拷下来时）。
    /// 用户设置（App Group 的 plist）按 `InspectSettings.candidates` 的顺序找：`settingsFile`（命令行 `--settings`）给了就只认它，
    /// 否则找给的目录与 `default.store` 所在目录；plist 只读、不拷副本（`PropertyListSerialization` 不会改它）。
    public static func load(storeDirectory: URL, settingsFile: URL? = nil) async throws -> InspectDataset {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: storeDirectory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw LoadError.notADirectory(storeDirectory.path)
        }
        let directory = try resolveStoreDirectory(storeDirectory)
        if let settingsFile, !fileManager.fileExists(atPath: settingsFile.path) {
            throw LoadError.missingSettingsFile(settingsFile.path)
        }
        let storeName = VitalsStoreLocation.storeFileName
        let hasWAL = fileManager.fileExists(atPath: directory.appendingPathComponent(storeName + "-wal").path)
        let hasSHM = fileManager.fileExists(atPath: directory.appendingPathComponent(storeName + "-shm").path)

        let workDirectory = fileManager.temporaryDirectory
            .appendingPathComponent("lr-inspect-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDirectory) }

        var names = [storeName, VitalsStoreLocation.schemaMarkerFileName]
        if hasWAL { names += [storeName + "-wal", storeName + "-shm"] }
        for name in names {
            let source = directory.appendingPathComponent(name)
            guard fileManager.fileExists(atPath: source.path) else { continue }
            try fileManager.copyItem(at: source, to: workDirectory.appendingPathComponent(name))
        }

        let marker = try? VitalsStoreLocation.readSchemaMarker(inStoreDirectory: workDirectory)
        let markerText = marker.map { "\($0.major).\($0.minor).\($0.patch)" }
        let current = VitalsSchema.schema.version
        let currentText = "\(current.major).\(current.minor).\(current.patch)"
        let storeURL = workDirectory.appendingPathComponent(storeName)
        let container: ModelContainer
        let openMode: String
        switch (marker == current, hasWAL) {
        case (true, true):
            do {
                container = try VitalsSchema.readOnlyContainer(at: storeURL)
                openMode = "只读容器（allowsSave: false；schema \(currentText)），读的是临时副本"
            } catch {
                container = try VitalsSchema.container(at: storeURL)
                openMode = "只读容器打不开（\(error)）：改用普通容器打开临时副本，只调读方法"
            }
        case (true, false):
            // WAL 模式写在主文件头里：没有 -wal / -shm 时 SQLite 的只读连接建不出它们，只读容器必然打不开（SQLITE_CANTOPEN）。
            container = try VitalsSchema.container(at: storeURL)
            openMode = "普通容器打开临时副本（缺 -wal 的 WAL 库只读连接打不开），只调读方法；schema \(currentText)"
        case (false, _):
            container = try VitalsSchema.container(at: storeURL)
            openMode = "schema 标记 \(markerText ?? "缺失") ≠ 当前 \(currentText)：在临时副本上迁移后读取（原始拷贝未动）"
        }
        let source = InspectDataset.StoreSource(
            directory: storeDirectory.path, hasWAL: hasWAL, hasSHM: hasSHM, schemaMarker: markerText, openMode: openMode
        )
        let settings = InspectSettings.load(
            candidates: InspectSettings.candidates(explicit: settingsFile, givenDirectory: storeDirectory, storeDirectory: directory)
        )
        return try await load(from: VitalsStore(modelContainer: container), source: source, settings: settings)
    }

    /// 从一个已经打开的 `VitalsStore` 读全部内容（只调读方法）。测试用内存库直接走这里；`settings` 缺省为默认设置（「未提供」）。
    public static func load(
        from store: VitalsStore, source: InspectDataset.StoreSource, settings: InspectSettings = .notProvided
    ) async throws -> InspectDataset {
        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        let sleeps = try await store.sleeps(from: .distantPast, to: .distantFuture)
        let recoveries = try await store.recoveries(forCycles: cycles.map(\.cycleID))
        let appleDailies = try await store.appleDailies(from: .distantPast, to: .distantFuture)
        let appleNights = try await store.appleNights(from: .distantPast, to: .distantFuture)
        let settlements = try await store.settlements(from: .distantPast, to: .distantFuture)

        let decoder = JSONDecoder()
        var degraded: [InspectDataset.DegradedEvent] = []
        var undecodable = 0
        for event in try await store.events(kind: EventLogEntry.degradedKind) {
            guard let detail = try? decoder.decode(DegradationDetail.self, from: event.detail) else {
                undecodable += 1
                continue
            }
            degraded.append(InspectDataset.DegradedEvent(
                recordedAt: event.recordedAt, cycleID: event.cycleID, key: detail.key, reason: detail.reason
            ))
        }

        let ageWeekly = try await store.events(kind: AgeService.weeklyEventKind).compactMap {
            try? decoder.decode(AgeWeeklyEvent.self, from: $0.detail)
        }
        let activities = try await store.events(kind: ActivityEquivalentsEvent.kind).compactMap {
            try? decoder.decode(ActivityEquivalentsEvent.self, from: $0.detail)
        }

        var rawCounts: [String: Int] = [:]
        for kind in ObservationKind.allCases {
            rawCounts[kind.rawValue] = try await store.observationCount(kind: kind, before: .distantFuture)
        }

        var storedSnapshot: InspectDataset.StoredSnapshot?
        if let stored = try await store.loadEngineSnapshot() {
            do {
                let snapshot = try decoder.decode(EngineSnapshot.self, from: stored.data)
                storedSnapshot = .init(engineVersion: stored.engineVersion, snapshot: snapshot, decodeError: nil)
            } catch {
                storedSnapshot = .init(engineVersion: stored.engineVersion, snapshot: nil, decodeError: String(describing: error))
            }
        }

        var reportEvents: [String: [EventLogSnapshot]] = [:]
        for event in try await store.events(kind: DailyReport.eventKind) {
            reportEvents[event.cycleID, default: []].append(event)
        }
        let reports = reportEvents.keys.sorted().compactMap { DailyReportLog.reports(in: reportEvents[$0] ?? []).last }
            .sorted { ($0.day, $0.cycleID.rawValue) < ($1.day, $1.cycleID.rawValue) }
        let shownCycleIDs = Set(try await store.events(kind: ReportShown.eventKind).map(\.cycleID))
        let shownCycles = shownCycleIDs.count
        // EV-1: the issued-readiness records (one per cycle) and the shown cycles that have none.
        let issuedReadinessEvents = try await store.events(kind: IssuedReadiness.eventKind)
        let issuedReadiness = IssuedReadinessLog.records(in: issuedReadinessEvents)
        let shownWithoutRecord = shownCycleIDs.subtracting(issuedReadiness.map(\.cycleID.rawValue)).count
        // The figure's daily age (shadow, 10 November 2026): the phone's records, one per cycle. Section 17.
        let figureAgeEvents = try await store.events(kind: FigureAgeShadow.eventKind)
        var digests: [Int: WeeklyDigest] = [:]
        for event in try await store.events(kind: WeeklyDigest.eventKind) {
            if let digest = try? CanonicalJSON.decode(WeeklyDigest.self, from: event.detail) { digests[digest.weekIndex] = digest }
        }
        var associationRuns: [Int: BehaviorAssociationRun] = [:]
        for event in try await store.events(kind: BehaviorAssociationRun.eventKind) {
            if let run = try? CanonicalJSON.decode(BehaviorAssociationRun.self, from: event.detail) { associationRuns[run.weekIndex] = run }
        }
        var feelAgreements: [Int: FeelAgreementReport] = [:]
        for event in try await store.events(kind: FeelAgreementReport.eventKind) {
            if let report = try? CanonicalJSON.decode(FeelAgreementReport.self, from: event.detail) { feelAgreements[report.weekIndex] = report }
        }

        // 阶段 7 Task 26：精神预报的记分卡、参数轨迹与标签条数（CanonicalJSON，秒级时刻）。
        let scorecards = try await store.events(kind: ForecastScorecard.eventKind)
            .compactMap { try? CanonicalJSON.decode(ForecastScorecard.self, from: $0.detail) }
            .sorted { $0.evaluatedAt < $1.evaluatedAt }
        let runs = try await store.events(kind: ForecastCalibrationRun.eventKind)
            .compactMap { try? CanonicalJSON.decode(ForecastCalibrationRun.self, from: $0.detail) }
            .sorted { $0.ranAt < $1.ranAt }
        // 阶段 7 Task 15：身体不适标签，与 `EngineService` 读的同一份。
        let userStateTags = try await UserStateTagSources.all(store: store, cycles: cycles)
        // 阶段 7 T28：每周实验分析（事件种类与 `AppCoreConstants.ExperimentData.analysisEventKind` 相同；InspectCore 不依赖 AppCore）。
        let experimentAnalyses = try await store.events(kind: InspectStoreLoader.experimentAnalysisEventKind)
            .compactMap { try? ExperimentCodec.decode(ExperimentAnalysis.self, from: $0.detail) }
        let sessionLabelEvents = try await store.events(kind: ForecastLabel.sessionEventKind)
        let checkInLabelEvents = try await store.events(kind: ForecastLabel.checkInEventKind)
        let sessionLabels = sessionLabelEvents.count
        let checkInLabels = checkInLabelEvents.count
        let checkInEvents = try await store.events(kind: FeelCheckIn.eventKind)
        let (checkIns, undecodableCheckInTimes) = Self.decoded(FeelCheckIn.self, from: checkInEvents)
        // LP2: labels by outcome, legacy meaning recovered from the retained check-ins as in `ForecastCalibrationJob`.
        let checkInAnswers = checkIns.map { checkIn -> ForecastLabelRecovery.CheckInAnswers in
            ForecastLabelRecovery.CheckInAnswers(recordedAt: checkIn.recordedAt, feel: checkIn.feel, energy: checkIn.energy)
        }
        let labelOutcomeCounts = Self.forecastLabelOutcomeCounts(
            sessionPayloads: sessionLabelEvents.map(\.detail), checkInPayloads: checkInLabelEvents.map(\.detail), checkIns: checkInAnswers
        )
        // LP3: issued forecasts and the explicit energy answers they are scored against (section 6d). Records stored without their
        // sleep episodes are made whole with the histories (31 October 2026); the storage summary measures the raw payloads.
        let issuedEvents = try await store.events(kind: IssuedForecast.eventKind)
        let historyEvents = try await store.events(kind: IssuedForecast.SleepHistory.eventKind)
        let histories = historyEvents.compactMap { try? CanonicalJSON.decode(IssuedForecast.SleepHistory.self, from: $0.detail) }
        let (decodedForecasts, undecodableForecastTimes) = Self.decoded(IssuedForecast.self, from: issuedEvents)
        let issuedForecasts = IssuedForecast.resolvingSleepHistories(decodedForecasts, histories: histories)
            .sorted { $0.issuedAt < $1.issuedAt }
        let issuedStorage = IssuedForecastStorage.measure(records: issuedEvents.map(\.detail), histories: historyEvents.map(\.detail))
        let energyResponses = checkIns.compactMap { EnergyResponse(checkIn: $0) }
        let linkedLabels = checkInLabelEvents.filter { event in
            (try? CanonicalJSON.decode(ForecastLabel.self, from: event.detail))?.checkInID != nil
        }.count

        return InspectDataset(
            cycles: FeatureRowBuilder.sortedByStart(cycles),
            sleeps: sleeps,
            recoveries: recoveries,
            appleDailies: appleDailies,
            settlements: settlements,
            degradedEvents: degraded,
            undecodableDegradedEvents: undecodable,
            eventCount: try await store.eventCount(),
            rawCounts: rawCounts,
            storedSnapshot: storedSnapshot,
            source: source,
            settings: settings,
            ageWeeklyEvents: ageWeekly,
            activityEvents: activities,
            dailyReports: reports,
            dailyReportEventCounts: reportEvents.mapValues(\.count),
            reportShownCycles: shownCycles,
            forecastScorecards: scorecards,
            forecastCalibrationRuns: runs,
            forecastSessionLabelCount: sessionLabels,
            forecastCheckInLabelCount: checkInLabels,
            forecastLabelOutcomeCounts: labelOutcomeCounts,
            weeklyDigests: digests.keys.sorted().compactMap { digests[$0] },
            associationRuns: associationRuns.keys.sorted().compactMap { associationRuns[$0] },
            feelAgreementReports: feelAgreements.keys.sorted().compactMap { feelAgreements[$0] },
            userStateTags: userStateTags,
            appleNights: appleNights,
            experimentAnalyses: experimentAnalyses,
            nightSourceTimeline: try await store.nightSourceTimeline(),
            issuedForecasts: issuedForecasts,
            energyResponses: energyResponses,
            issuedForecastStorage: issuedStorage,
            feelCheckIns: checkIns,
            linkedCheckInLabelCount: linkedLabels,
            undecodableTrialEventTimes: undecodableForecastTimes + undecodableCheckInTimes,
            issuedReadiness: issuedReadiness,
            issuedReadinessEventCount: issuedReadinessEvents.count,
            shownCyclesWithoutIssuedReadiness: shownWithoutRecord,
            figureAgeShadows: FigureAgeShadowLog.records(in: figureAgeEvents),
            figureAgeShadowEventCount: figureAgeEvents.count
        )
    }

    /// The payloads of `events` that decode as `Value` (`CanonicalJSON`, in order), and when each of the others was recorded (the
    /// LP6 analysis counts undecodable records and check-ins by period, protocol section 14).
    static func decoded<Value: Decodable>(_ type: Value.Type, from events: [EventLogSnapshot]) -> (values: [Value], undecodable: [Date]) {
        var values: [Value] = []
        var undecodable: [Date] = []
        for event in events {
            if let value = try? CanonicalJSON.decode(Value.self, from: event.detail) {
                values.append(value)
            } else {
                undecodable.append(event.recordedAt)
            }
        }
        return (values, undecodable)
    }

    /// 每周实验分析的事件种类（= `AppCoreConstants.ExperimentData.analysisEventKind`）。
    static let experimentAnalysisEventKind = "experimentAnalysis"

    /// `directory/default.store` 或 `directory/VitalsStore/default.store`，取先存在的那个所在目录。
    static func resolveStoreDirectory(_ directory: URL) throws -> URL {
        let fileManager = FileManager.default
        let direct = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
        if fileManager.fileExists(atPath: direct.path) { return directory }
        let nested = directory.appendingPathComponent(VitalsStoreLocation.storeDirectoryName, isDirectory: true)
        if fileManager.fileExists(atPath: nested.appendingPathComponent(VitalsStoreLocation.storeFileName).path) {
            return nested
        }
        throw LoadError.missingStoreFile(directory.path)
    }
}

extension InspectStoreLoader {
    /// Forecast labels by outcome (research handoff LP2): every decodable label payload once, pre-3.7.0 payloads recovered with
    /// `ForecastLabelRecovery` (session kind → session rating; check-in kind → energy / feeling from the retained check-ins, else
    /// legacy unknown). Undecodable payloads are skipped.
    static func forecastLabelOutcomeCounts(
        sessionPayloads: [Data], checkInPayloads: [Data], checkIns: [ForecastLabelRecovery.CheckInAnswers]
    ) -> [ForecastLabelOutcome: Int] {
        var counts: [ForecastLabelOutcome: Int] = [:]
        for payload in sessionPayloads {
            guard let label = try? CanonicalJSON.decode(ForecastLabel.self, from: payload) else { continue }
            counts[ForecastLabelRecovery.sessionLabel(label).outcome, default: 0] += 1
        }
        for payload in checkInPayloads {
            guard let label = try? CanonicalJSON.decode(ForecastLabel.self, from: payload) else { continue }
            counts[ForecastLabelRecovery.checkInLabel(label, checkIns: checkIns).outcome, default: 0] += 1
        }
        return counts
    }
}
