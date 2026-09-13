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

    /// 与 `DailySettlement` 逐字段对应（15 个字段全带）。这是唯一的备份通道，
    /// `headline`/`advice` 是当时实际展示给用户的文本（重放未必逐字相同），
    /// `sourceUpdatedAt` 是检测 WHOOP 事后重算的依据，都不能丢。
    public struct Settlement: Sendable, Codable, Equatable {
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

        public init(
            cycleID: String, sleepID: String, sourceUpdatedAt: Date, settledAt: Date,
            microlives: Double, microlivesLower: Double, microlivesUpper: Double,
            baselineAgeLower: Double, baselineAgeUpper: Double,
            statusTier: Int, contextLabels: [String],
            headline: String, advice: String, dataQuality: String, isProvisional: Bool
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

    public let schemaVersion: Int
    public let engineVersion: String
    public let exportedAt: Date
    public let observations: [Observation]
    public let settlements: [Settlement]
    public let events: [Event]
    public let journalTags: [JournalTag]

    public init(
        schemaVersion: Int, engineVersion: String, exportedAt: Date,
        observations: [Observation], settlements: [Settlement], events: [Event],
        journalTags: [JournalTag]
    ) {
        self.schemaVersion = schemaVersion
        self.engineVersion = engineVersion
        self.exportedAt = exportedAt
        self.observations = observations
        self.settlements = settlements
        self.events = events
        self.journalTags = journalTags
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
