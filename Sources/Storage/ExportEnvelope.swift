import Foundation

/// 导出的载荷。版本号让未来的导入器能判断兼容性。
public struct ExportEnvelope: Sendable, Codable, Equatable {
    public struct Observation: Sendable, Codable, Equatable {
        public let kind: String
        public let externalID: String
        public let payload: Data
        public let observedAt: Date
        /// 我们把它拉下来的时刻——溯源字段：区分"来源就是这个时间"与"我们拉晚了"。
        public let fetchedAt: Date
        public let sourceUpdatedAt: Date

        public init(
            kind: String, externalID: String, payload: Data,
            observedAt: Date, fetchedAt: Date, sourceUpdatedAt: Date
        ) {
            self.kind = kind
            self.externalID = externalID
            self.payload = payload
            self.observedAt = observedAt
            self.fetchedAt = fetchedAt
            self.sourceUpdatedAt = sourceUpdatedAt
        }
    }

    /// `DailySettlement`'s 28 fields, field for field: the 15 settled in phases 1 and 2, and in `ageColumns` the 13 age and
    /// microlife columns phase 3 added. This is the only backup channel: `headline`/`advice` are the text the user was actually
    /// shown (a replay need not reproduce it word for word), and `sourceUpdatedAt` is how WHOOP's later rescoring is detected;
    /// none of it may be lost.
    ///
    /// `ageColumns` was added on 29 October 2026. Backups written before then carry only the 15 fields, and restoring one used to
    /// overwrite a row's 13 columns with their defaults (an empty ladder stopped Home's picture). Such a backup has no
    /// `ageColumns` key and decodes it as nil: the synthesized `Codable` reads an optional with `decodeIfPresent` and writes it
    /// with `encodeIfPresent`, so a row without the group encodes the same keys as before (`ExportTests` pins both).
    /// `VitalsStore.exportEnvelope()` leaves the group out for a row whose 13 columns are all at their defaults
    /// (`AgeColumns.unset`: no age settlement wrote them), so restoring an old backup and exporting again gives the same rows,
    /// and defaults never travel to overwrite real values. `importEnvelope` restores all 28 when the row carries the group;
    /// when it does not, it keeps a local row's 13 columns and writes the defaults only into a new row.
    public struct Settlement: Sendable, Codable, Equatable {
        /// The 13 age and microlife columns phase 3 (Task 10) added to `DailySettlement` in schema 3.0.0, field for field,
        /// as `DailySettlementSnapshot` holds them. They travel as one group, all or none, so a restore never mixes a backup's
        /// columns with a local row's. `ageDisplayDelta` nil means calibrating, as in the store; `ladderPayload` is the ladder
        /// JSON, carried verbatim.
        public struct AgeColumns: Sendable, Codable, Equatable {
            public let ageDelta: Double
            public let ageDisplayDelta: Int?
            public let ageIsCalibrating: Bool
            public let ageLine: String
            public let ageWeekIndex: Int
            public let statusAdjustmentYears: Double
            public let microlivesSleepComponent: Double
            public let microlivesStepsComponent: Double
            public let microlivesIsEvaluable: Bool
            public let ladderPayload: Data
            public let hasSleepRecord: Bool
            public let watchWornYesterday: Bool
            public let ageEngineVersion: String

            public init(
                ageDelta: Double, ageDisplayDelta: Int?, ageIsCalibrating: Bool, ageLine: String, ageWeekIndex: Int,
                statusAdjustmentYears: Double, microlivesSleepComponent: Double, microlivesStepsComponent: Double,
                microlivesIsEvaluable: Bool, ladderPayload: Data, hasSleepRecord: Bool, watchWornYesterday: Bool,
                ageEngineVersion: String
            ) {
                self.ageDelta = ageDelta
                self.ageDisplayDelta = ageDisplayDelta
                self.ageIsCalibrating = ageIsCalibrating
                self.ageLine = ageLine
                self.ageWeekIndex = ageWeekIndex
                self.statusAdjustmentYears = statusAdjustmentYears
                self.microlivesSleepComponent = microlivesSleepComponent
                self.microlivesStepsComponent = microlivesStepsComponent
                self.microlivesIsEvaluable = microlivesIsEvaluable
                self.ladderPayload = ladderPayload
                self.hasSleepRecord = hasSleepRecord
                self.watchWornYesterday = watchWornYesterday
                self.ageEngineVersion = ageEngineVersion
            }
        }

        public let cycleID: String
        public let sleepID: String
        public let sourceUpdatedAt: Date
        public let settledAt: Date
        public let microlives: Double
        public let microlivesLower: Double
        public let microlivesUpper: Double
        public let baselineAgeLower: Double
        public let baselineAgeUpper: Double
        public let statusTier: Int
        public let contextLabels: [String]
        public let headline: String
        public let advice: String
        public let dataQuality: String
        public let isProvisional: Bool
        /// The 13 age and microlife columns; nil = not carried (a backup from before 29 October 2026, or a row whose columns
        /// are all at their defaults). See the type's documentation.
        public let ageColumns: AgeColumns?

        public init(
            cycleID: String, sleepID: String, sourceUpdatedAt: Date, settledAt: Date,
            microlives: Double, microlivesLower: Double, microlivesUpper: Double,
            baselineAgeLower: Double, baselineAgeUpper: Double,
            statusTier: Int, contextLabels: [String],
            headline: String, advice: String, dataQuality: String, isProvisional: Bool,
            ageColumns: AgeColumns? = nil
        ) {
            self.cycleID = cycleID
            self.sleepID = sleepID
            self.sourceUpdatedAt = sourceUpdatedAt
            self.settledAt = settledAt
            self.microlives = microlives
            self.microlivesLower = microlivesLower
            self.microlivesUpper = microlivesUpper
            self.baselineAgeLower = baselineAgeLower
            self.baselineAgeUpper = baselineAgeUpper
            self.statusTier = statusTier
            self.contextLabels = contextLabels
            self.headline = headline
            self.advice = advice
            self.dataQuality = dataQuality
            self.isProvisional = isProvisional
            self.ageColumns = ageColumns
        }
    }

    public struct Event: Sendable, Codable, Equatable {
        public let recordedAt: Date
        public let cycleID: String
        public let kind: String
        public let detail: Data

        public init(recordedAt: Date, cycleID: String, kind: String, detail: Data) {
            self.recordedAt = recordedAt
            self.cycleID = cycleID
            self.kind = kind
            self.detail = detail
        }
    }

    /// 与 `JournalTag` 逐字段对应。这是全库唯一无法从原始观测重放出来的数据——
    /// WHOOP API 没有 journal 端点，只能从 app 内 Data Export 的 CSV 人工导入，
    /// 也是唯一能把酒精夜与疾病夜分开的数据。丢了就永久没了。
    public struct JournalTag: Sendable, Codable, Equatable {
        public let cycleStart: Date
        public let cycleEnd: Date
        public let question: String
        public let answeredYes: Bool
        public let notes: String

        public init(
            cycleStart: Date, cycleEnd: Date, question: String, answeredYes: Bool, notes: String
        ) {
            self.cycleStart = cycleStart
            self.cycleEnd = cycleEnd
            self.question = question
            self.answeredYes = answeredYes
            self.notes = notes
        }
    }

    /// 与 `SceneSnapshotRecord` 逐字段对应（阶段 3 Task 10）。只导最近
    /// `VitalsStore.keepSceneSnapshots` 行——它本身就是"最近状态"的快照，不是需要完整
    /// 保留的历史数据，帮不上事后分析，没必要让备份文件无限增长。
    public struct SceneSnapshot: Sendable, Codable, Equatable {
        public let cycleID: String
        public let generatedAt: Date
        public let reason: String
        public let payload: Data

        public init(cycleID: String, generatedAt: Date, reason: String, payload: Data) {
            self.cycleID = cycleID
            self.generatedAt = generatedAt
            self.reason = reason
            self.payload = payload
        }
    }

    /// 与 `FocusSessionRecord` 逐字段对应（阶段 3 Task 10）。
    public struct FocusSession: Sendable, Codable, Equatable {
        public let sessionID: String
        public let kind: String
        public let start: Date
        public let end: Date?
        public let endReason: String?
        public let statusTier: Int?
        public let readingMinutes: Int
        public let walkingMinutes: Int
        public let segmentsPayload: Data
        public let costPayload: Data?
        public let selfRating: Int?
        public let experimentArm: String?
        public let hrCoverage: Double

        public init(
            sessionID: String, kind: String, start: Date, end: Date?, endReason: String?,
            statusTier: Int?, readingMinutes: Int, walkingMinutes: Int,
            segmentsPayload: Data, costPayload: Data?,
            selfRating: Int?, experimentArm: String?, hrCoverage: Double
        ) {
            self.sessionID = sessionID
            self.kind = kind
            self.start = start
            self.end = end
            self.endReason = endReason
            self.statusTier = statusTier
            self.readingMinutes = readingMinutes
            self.walkingMinutes = walkingMinutes
            self.segmentsPayload = segmentsPayload
            self.costPayload = costPayload
            self.selfRating = selfRating
            self.experimentArm = experimentArm
            self.hrCoverage = hrCoverage
        }
    }

    /// 与 `ExperimentUnitRecord` 逐字段对应（阶段 4 Task 8）。规格 9.2 实验的随机化日志与段级结局：自评只有这里有，
    /// 从原始观测重放不出来，必须进备份。`payload` 是 `Experiment.ExperimentUnit` 的 JSON，原样搬运。
    public struct ExperimentUnit: Sendable, Codable, Equatable {
        public let unitID: String
        public let sessionID: String
        public let readingIndex: Int
        public let cycleID: String
        public let plannedStart: Date
        public let payload: Data
        public let updatedAt: Date

        public init(
            unitID: String, sessionID: String, readingIndex: Int, cycleID: String,
            plannedStart: Date, payload: Data, updatedAt: Date
        ) {
            self.unitID = unitID
            self.sessionID = sessionID
            self.readingIndex = readingIndex
            self.cycleID = cycleID
            self.plannedStart = plannedStart
            self.payload = payload
            self.updatedAt = updatedAt
        }
    }

    public let schemaVersion: Int
    public let engineVersion: String
    public let exportedAt: Date
    public let observations: [Observation]
    public let settlements: [Settlement]
    public let events: [Event]
    public let journalTags: [JournalTag]
    /// 阶段 3 Task 10 新增，只导最近 48 行（见 `SceneSnapshot` 类型文档）。
    public let sceneSnapshots: [SceneSnapshot]
    /// 阶段 3 Task 10 新增，全量导出（没有行数上限）。
    public let focusSessions: [FocusSession]
    /// 阶段 4 Task 8 新增（V4），全量导出，按 `plannedStart` 升序。
    public let experimentUnits: [ExperimentUnit]
    /// 阶段 4 收口新增：App Group 里要随备份走的持久状态（见 `AppState`）。nil = 加这一段之前的旧备份，或调用方没有传
    ///（只含 journal 标签的 CSV 导入信封）；导入时 nil 什么也不写。不是库里的表，`schemaVersion` 不因它变。
    public let appState: AppState?

    public init(
        schemaVersion: Int, engineVersion: String, exportedAt: Date,
        observations: [Observation], settlements: [Settlement], events: [Event],
        journalTags: [JournalTag],
        sceneSnapshots: [SceneSnapshot] = [],
        focusSessions: [FocusSession] = [],
        experimentUnits: [ExperimentUnit] = [],
        appState: AppState? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.engineVersion = engineVersion
        self.exportedAt = exportedAt
        self.observations = observations
        self.settlements = settlements
        self.events = events
        self.journalTags = journalTags
        self.sceneSnapshots = sceneSnapshots
        self.focusSessions = focusSessions
        self.experimentUnits = experimentUnits
        self.appState = appState
    }

    // MARK: - Codable（新增的表向后兼容：旧黄金向量的 JSON 里没有这些键）

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, engineVersion, exportedAt, observations, settlements, events, journalTags
        case sceneSnapshots, focusSessions
        case experimentUnits
        case appState
    }

    /// 手写 `init(from:)`：`sceneSnapshots`/`focusSessions`（阶段 3）与 `experimentUnits`（阶段 4）用
    /// `decodeIfPresent(...) ?? []`，`appState`（阶段 4 收口）用 `decodeIfPresent`，这样更早写死的载荷（包括 `GoldenVector`，
    /// 字段里本来就没有这些键）仍然能解出来——`ImportTests.goldenVectorImports`/`ExportTests.goldenVectorDecodes`
    /// 守着这一点。`encode(to:)` 不用手写，编译器按上面的 `CodingKeys` 自动合成
    /// （这个仓库里 `Segment.swift`/`Rhythm.swift` 是同款先例）；合成的编码对可选属性用 `encodeIfPresent`，
    /// `appState == nil` 的信封编出来与加这一段之前逐键相同。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        engineVersion = try container.decode(String.self, forKey: .engineVersion)
        exportedAt = try container.decode(Date.self, forKey: .exportedAt)
        observations = try container.decode([Observation].self, forKey: .observations)
        settlements = try container.decode([Settlement].self, forKey: .settlements)
        events = try container.decode([Event].self, forKey: .events)
        journalTags = try container.decode([JournalTag].self, forKey: .journalTags)
        sceneSnapshots = try container.decodeIfPresent([SceneSnapshot].self, forKey: .sceneSnapshots) ?? []
        focusSessions = try container.decodeIfPresent([FocusSession].self, forKey: .focusSessions) ?? []
        experimentUnits = try container.decodeIfPresent([ExperimentUnit].self, forKey: .experimentUnits) ?? []
        appState = try container.decodeIfPresent(AppState.self, forKey: .appState)
    }
}

public enum ExportError: Error, Sendable, Equatable {
    /// 密码错误，或密文/文件头被篡改 —— AES-GCM 无法区分这两者，这是设计使然。
    case wrongPassphrase
    case corrupted
    case unsupportedVersion(Int)
    /// 空口令：现在拒绝，而不是产出一份任何人都能打开的"加密"文件。
    case emptyPassphrase
    /// 系统随机数生成失败（`SecRandomCopyBytes` 非成功状态）。这一刻还没有产出任何文件，
    /// 不应归为 `.corrupted`（会让用户以为文件坏了、反复重试解密）。
    case randomGenerationFailed
    /// 迭代数无效（必须 > 0）。`iterations = 0` 会让 PBKDF2 在不报错的情况下
    /// 只产出全零密钥——这是调用方传参错误，必须在真正派生密钥之前挡住，
    /// 不能等它悄悄变成一份谁都能解开的"加密"文件。
    case invalidIterations
    /// `CCKeyDerivationPBKDF` 返回了非成功状态。正常参数下不应该发生；一旦发生，
    /// 说明底层系统调用失败了，绝不能把这时候的输出缓冲区（可能是全零）当成密钥用。
    case keyDerivationFailed
}
