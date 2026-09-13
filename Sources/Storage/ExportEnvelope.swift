import Foundation

/// 导出的载荷。版本号让未来的导入器能判断兼容性。
public struct ExportEnvelope: Sendable, Codable, Equatable {
    public struct Observation: Sendable, Codable, Equatable {
        public let kind: String
        public let externalID: String
        public let payload: Data
        public let observedAt: Date
        public let sourceUpdatedAt: Date

        public init(
            kind: String, externalID: String, payload: Data,
            observedAt: Date, sourceUpdatedAt: Date
        ) {
            self.kind = kind
            self.externalID = externalID
            self.payload = payload
            self.observedAt = observedAt
            self.sourceUpdatedAt = sourceUpdatedAt
        }
    }

    public struct Settlement: Sendable, Codable, Equatable {
        public let cycleID: String
        public let settledAt: Date
        public let microlives: Double
        public let dataQuality: String
        public let isProvisional: Bool

        public init(
            cycleID: String, settledAt: Date, microlives: Double,
            dataQuality: String, isProvisional: Bool
        ) {
            self.cycleID = cycleID
            self.settledAt = settledAt
            self.microlives = microlives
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

    public let schemaVersion: Int
    public let engineVersion: String
    public let exportedAt: Date
    public let observations: [Observation]
    public let settlements: [Settlement]
    public let events: [Event]

    public init(
        schemaVersion: Int, engineVersion: String, exportedAt: Date,
        observations: [Observation], settlements: [Settlement], events: [Event]
    ) {
        self.schemaVersion = schemaVersion
        self.engineVersion = engineVersion
        self.exportedAt = exportedAt
        self.observations = observations
        self.settlements = settlements
        self.events = events
    }
}

public enum ExportError: Error, Sendable, Equatable {
    /// 密码错误，或密文被篡改 —— AES-GCM 无法区分这两者，这是设计使然。
    case wrongPassphrase
    case corrupted
    case unsupportedVersion(Int)
}
