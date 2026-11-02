import Foundation
import SceneEngine
import VitalsCore

/// How the stored issued forecasts hold their issue-time inputs (31 October 2026, `IssuedForecast+SleepHistory`), for section 6d:
/// records that share a sleep history, records that embed their inputs (stored before then), records without inputs (before LP6),
/// records whose history is missing or damaged, the histories themselves, and the bytes on disk. Pure; the loader measures the raw
/// event payloads.
public struct IssuedForecastStorage: Sendable, Equatable {
    public var records = 0
    /// Stored without their sleep episodes, naming a history.
    public var sharingHistory = 0
    /// Stored with their inputs whole (the form before 31 October 2026).
    public var embedded = 0
    /// Stored without issue-time inputs (written before LP6).
    public var withoutInputs = 0
    /// Sharing records whose history is missing or damaged: they read as records without inputs.
    public var unresolved = 0
    public var histories = 0
    /// Histories that do not decode or whose content no longer matches their digest.
    public var damagedHistories = 0
    /// Intact histories no stored record names (a record refused after its history was written).
    public var unreferencedHistories = 0
    /// Bytes of the record payloads and of the history payloads (event details).
    public var recordBytes = 0
    public var historyBytes = 0
    /// Bytes of the embedded records alone, and of the sharing ones alone.
    public var embeddedBytes = 0
    public var sharingBytes = 0

    public init() {}

    /// The summary of the stored `records` and `histories` payloads (event details); undecodable records are not counted.
    public static func measure(records: [Data], histories: [Data]) -> IssuedForecastStorage {
        var storage = IssuedForecastStorage()
        var decoded: [IssuedForecast.SleepHistory] = []
        for payload in histories {
            storage.histories += 1
            storage.historyBytes += payload.count
            guard let history = try? CanonicalJSON.decode(IssuedForecast.SleepHistory.self, from: payload), history.isIntact else {
                storage.damagedHistories += 1
                continue
            }
            decoded.append(history)
        }
        let byDigest = IssuedForecast.sleepHistoriesByDigest(decoded)
        var named: Set<String> = []
        for payload in records {
            guard let record = try? CanonicalJSON.decode(IssuedForecast.self, from: payload) else { continue }
            storage.records += 1
            storage.recordBytes += payload.count
            if let shared = record.sharedSleepInputs, record.forecastInputs == nil {
                storage.sharingHistory += 1
                storage.sharingBytes += payload.count
                named.insert(shared.sleepHistoryDigest)
                if record.resolvingSleepHistory(byDigest).awaitsSleepHistory { storage.unresolved += 1 }
            } else if record.forecastInputs != nil {
                storage.embedded += 1
                storage.embeddedBytes += payload.count
            } else {
                storage.withoutInputs += 1
            }
        }
        storage.unreferencedHistories = Set(byDigest.keys).subtracting(named).count
        return storage
    }

    /// Record and history bytes together per record; nil without records.
    public var bytesPerRecord: Double? {
        records > 0 ? Double(recordBytes + historyBytes) / Double(records) : nil
    }
}
