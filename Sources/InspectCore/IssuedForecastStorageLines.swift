import Foundation

/// Section 6d, storage: how the issued records hold their issue-time inputs and what that costs on disk (31 October 2026,
/// `IssuedForecast+SleepHistory`). Operations only.
enum IssuedForecastStorageLines {

    static func lines(_ storage: IssuedForecastStorage) -> [String] {
        var lines = ["#### Storage of the issued records (sleep histories stored once)", ""]
        guard storage.records > 0 else { return lines + ["No issued forecasts recorded yet."] }
        lines.append(
            "Records \(storage.records): \(storage.sharingHistory) share a sleep history, \(storage.embedded) embed their inputs "
                + "(stored before 31 October 2026), \(storage.withoutInputs) have none (before LP6)."
        )
        lines.append(
            "Histories \(storage.histories): damaged \(storage.damagedHistories), named by no record \(storage.unreferencedHistories). "
                + "Records that could not be made whole: \(storage.unresolved)."
        )
        let perRecord: String = storage.bytesPerRecord.map { InspectFormat.number($0, 0) } ?? "—"
        var means: [String] = []
        if storage.sharingHistory > 0 {
            means.append("a sharing record alone \(Self.mean(storage.sharingBytes, storage.sharingHistory))")
        }
        if storage.embedded > 0 {
            means.append("an embedded one \(Self.mean(storage.embeddedBytes, storage.embedded))")
        }
        lines.append(
            "Bytes: records \(storage.recordBytes), histories \(storage.historyBytes); \(perRecord) per record together"
                + (means.isEmpty ? "." : " (" + means.joined(separator: ", ") + ").")
        )
        if storage.unresolved > 0 || storage.damagedHistories > 0 {
            lines.append("⚠ Some records cannot recompute from the store: their sleep history is missing or damaged.")
        }
        return lines
    }

    /// The mean of `bytes` over `count` (> 0) records, rounded.
    private static func mean(_ bytes: Int, _ count: Int) -> String {
        InspectFormat.number(Double(bytes) / Double(count), 0)
    }
}
