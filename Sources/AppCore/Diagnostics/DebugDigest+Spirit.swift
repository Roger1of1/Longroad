import Foundation
import SceneEngine

extension DebugDigest {

    /// The drawn reading of a snapshot's base in one line (LP4 Step C): "reported high 4 09:30–12:30", "predicted steady 07:00–13:00
    /// (capped from high)", "unknown notReported"; "—" for a snapshot without one (the `.morningTier` rollback, before 3.11.0).
    static func spiritSummary(_ reading: SpiritReading?, timeZone: TimeZone) -> String {
        guard let reading else { return "—" }
        var parts = [reading.source.rawValue]
        if let band = reading.band { parts.append(band.rawValue) }
        if let value = reading.value { parts.append(String(value)) }
        if let noReport = reading.noReport, reading.band == nil { parts.append(noReport.rawValue) }
        if let start = reading.observedAt, let end = reading.expiresAt {
            parts.append("\(timestamp(start, timeZone: timeZone))–\(timestamp(end, timeZone: timeZone))")
        }
        if let uncapped = reading.uncappedBand { parts.append("(capped from \(uncapped.rawValue))") }
        return parts.joined(separator: " ")
    }
}
