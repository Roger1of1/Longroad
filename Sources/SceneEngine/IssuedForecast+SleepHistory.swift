import Foundation
import VitalsCore

/// The stored form of issued-forecast records (31 October 2026; LP6 protocol section 11, LP3 items 1, 4 and 5).
///
/// Each record keeps the complete issue-time `ForecastInputs` so that every band in it recomputes bit for bit. Most of their bytes
/// are the sleep episodes (the 35-day history the scene reads), and consecutive records repeat the same history. So the recorder
/// stores the episodes once per distinct set, as a `SleepHistory` event addressed by the SHA-256 of their canonical encoding, and
/// the record keeps every other input with the digest (`SharedSleepInputs`). Records stay immutable: nothing is ever rewritten,
/// and a history is never edited (same content, same digest, same bytes).
///
/// - **Write** (`storageForm()`): the record without `forecastInputs`, with `sharedSleepInputs`, and the history.
/// - **Read** (`resolvingSleepHistory`): the stored record and its history give back the record as issued: equal, and with the
///   canonical bytes of the same record stored whole. A history is used only when its content matches its digest
///   (`SleepHistory.isIntact`) and its length matches the record's. A record whose history is missing or damaged stays as it is
///   (no `forecastInputs`), so recomputation treats it like a record without stored inputs and never guesses.
/// - **Old records** embed their inputs (no `sharedSleepInputs`) and are read unchanged.
/// - **Export**: histories are events, so the encrypted backup carries them with the records; "delete WHOOP data" and "delete all
///   data" remove them with the records (the event kind is not retained).
extension IssuedForecast {

    /// The sleep episodes of issue-time forecast inputs, stored once for every record that used the same set.
    ///
    /// Event kind `eventKind`; detail = `CanonicalJSON` of this type. The recorder stores it on the cycle of the record that first
    /// uses it in that cycle (at that record's issue time) and adds no copy while the cycle already holds the same bytes, so every
    /// record finds its history on its own cycle.
    public struct SleepHistory: Sendable, Equatable, Codable {
        public static let eventKind = "issuedForecastSleepHistory"

        /// 64 lowercase hexadecimal digits: SHA-256 of `CanonicalJSON.encode(episodes)`.
        public let digest: String
        /// In the order the forecast inputs held them.
        public let episodes: [SleepEpisode]

        public init(digest: String, episodes: [SleepEpisode]) {
            self.digest = digest
            self.episodes = episodes
        }

        /// The history of `episodes` with its digest; nil when they cannot be encoded (a non-finite time).
        public init?(episodes: [SleepEpisode]) {
            guard let digest = Self.digest(of: episodes) else { return nil }
            self.init(digest: digest, episodes: episodes)
        }

        /// SHA-256 of `CanonicalJSON.encode(episodes)` in lowercase hexadecimal; nil when they cannot be encoded.
        public static func digest(of episodes: [SleepEpisode]) -> String? {
            guard let data = try? CanonicalJSON.encode(episodes) else { return nil }
            return ContentDigest.sha256Hex(data)
        }

        /// Whether the content still matches the digest (a decoded history re-encodes to the bytes it was addressed by).
        public var isIntact: Bool {
            Self.digest(of: episodes) == digest
        }
    }

    /// Issue-time forecast inputs as a stored record holds them: every field but the sleep episodes, which are in the
    /// `SleepHistory` named by `sleepHistoryDigest`.
    public struct SharedSleepInputs: Sendable, Equatable, Codable {
        /// The `SleepHistory.digest` of the episodes.
        public let sleepHistoryDigest: String
        /// How many episodes that history holds (checked when the record is made whole).
        public let sleepEpisodeCount: Int
        /// The issue-time inputs with `episodes` empty; every other field as issued.
        public let inputs: ForecastInputs

        public init(sleepHistoryDigest: String, sleepEpisodeCount: Int, inputs: ForecastInputs) {
            self.sleepHistoryDigest = sleepHistoryDigest
            self.sleepEpisodeCount = sleepEpisodeCount
            self.inputs = inputs
        }
    }

    /// The form the recorder stores: this record with its sleep episodes moved to a history, and that history. nil when there is
    /// nothing to move (no `forecastInputs`) or the episodes cannot be encoded: the record is then stored as it is.
    public func storageForm() -> (record: IssuedForecast, sleepHistory: SleepHistory)? {
        guard let inputs = forecastInputs, let history = SleepHistory(episodes: inputs.episodes) else { return nil }
        let shared = SharedSleepInputs(
            sleepHistoryDigest: history.digest, sleepEpisodeCount: history.episodes.count, inputs: inputs.replacingEpisodes([])
        )
        return (replacingInputs(forecastInputs: nil, sharedSleepInputs: shared), history)
    }

    /// A stored record whose inputs are still apart from their sleep history.
    public var awaitsSleepHistory: Bool {
        forecastInputs == nil && sharedSleepInputs != nil
    }

    /// The record made whole with `histories` (by digest, from `sleepHistoriesByDigest`): the record as issued. Unchanged when it
    /// does not await a history, or its history is missing, damaged or of another length.
    public func resolvingSleepHistory(_ histories: [String: SleepHistory]) -> IssuedForecast {
        guard forecastInputs == nil, let shared = sharedSleepInputs, let history = histories[shared.sleepHistoryDigest],
              history.digest == shared.sleepHistoryDigest, history.episodes.count == shared.sleepEpisodeCount
        else { return self }
        return replacingInputs(forecastInputs: shared.inputs.replacingEpisodes(history.episodes), sharedSleepInputs: nil)
    }

    /// The intact histories among `histories`, by digest (damaged ones are left out; copies with one digest are the same content).
    public static func sleepHistoriesByDigest(_ histories: [SleepHistory]) -> [String: SleepHistory] {
        var byDigest: [String: SleepHistory] = [:]
        for history in histories where byDigest[history.digest] == nil && history.isIntact {
            byDigest[history.digest] = history
        }
        return byDigest
    }

    /// `records` made whole with the intact `histories` (order kept).
    public static func resolvingSleepHistories(_ records: [IssuedForecast], histories: [SleepHistory]) -> [IssuedForecast] {
        guard records.contains(where: \.awaitsSleepHistory) else { return records }
        let byDigest = sleepHistoriesByDigest(histories)
        return records.map { $0.resolvingSleepHistory(byDigest) }
    }
}
