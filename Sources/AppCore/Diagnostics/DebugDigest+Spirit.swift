import Foundation
import SceneEngine

extension DebugDigest {

    /// LP4 Step B (design §5.2): the current-energy reading as debug rows — the shadow reading (`SceneService.shadowSpiritReading()`)
    /// until Step C, then the snapshot's own. Labels follow the debug page's language; values are the raw enum names and ISO 8601
    /// times in `timeZone`; a missing field is "—", and a nil reading gives every row "—".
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

    public static func spiritReadingRows(_ reading: SpiritReading?, timeZone: TimeZone) -> [DebugRow] {
        func time(_ date: Date?) -> String { date.map { timestamp($0, timeZone: timeZone) } ?? "—" }
        return [
            DebugRow(label: "精神头来源（影子）", value: reading?.source.rawValue ?? "—"),
            DebugRow(label: "精神头档", value: reading?.band?.rawValue ?? "—"),
            DebugRow(label: "精力回答", value: reading?.value.map(String.init) ?? "—"),
            DebugRow(label: "自何时", value: time(reading?.observedAt)),
            DebugRow(label: "到何时", value: time(reading?.expiresAt)),
            DebugRow(label: "为何没用回答", value: reading?.noReport?.rawValue ?? "—"),
            DebugRow(label: "上次回答", value: time(reading?.lastReportAt)),
        ]
    }
}
