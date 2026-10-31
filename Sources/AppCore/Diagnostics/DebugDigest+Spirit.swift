import Foundation
import SceneEngine

extension DebugDigest {

    /// LP4 Step B (design §5.2): the current-energy reading as debug rows — the shadow reading (`SceneService.shadowSpiritReading()`)
    /// until Step C, then the snapshot's own. Labels follow the debug page's language; values are the raw enum names and ISO 8601
    /// times in `timeZone`; a missing field is "—", and a nil reading gives every row "—".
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
