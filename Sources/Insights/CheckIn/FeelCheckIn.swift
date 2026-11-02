import Foundation

/// 一次「现在感觉怎样」（B4；R-P7-40）：1–5，可选同一张卡的精力 1–5。
///
/// **Typed energy record** (31 October 2026; LP6 protocol section 11, LP2 items 1 and 3): with an energy answer this event is the
/// typed energy record the trial reads: id, value 1–5 (`energy`), question id and version (`energyQuestion`), `recordedAt` (the answer
/// time; the app stores the event at that instant, so it is also when the answer was available), time-zone offset, surface
/// (`entry`), and the exposure (`exposure`). The `.energy` forecast label written with it links back by `ForecastLabel.checkInID`.
/// The three fields added then are optional and decode as nil ("not recorded") from older payloads; nil is not encoded, so a check-in
/// without them keeps the bytes it had (and so do the daily reports that embed one).
///
/// `context` (1 November 2026, research EV-2) follows the same rule: optional, nil not encoded, nil from older payloads.
public struct FeelCheckIn: Sendable, Equatable, Codable {
    /// `feel.<秒>`。
    public let id: String
    public let recordedAt: Date
    public let timezoneOffset: TimeInterval
    public let slot: CheckInSlot
    /// 1…5。
    public let feel: Int
    /// 1…5，可选。
    public let energy: Int?
    /// The surface the check-in was answered on.
    public let entry: CheckInEntry
    /// The feel question as asked; nil = not recorded (check-ins stored before 31 October 2026).
    public let feelQuestion: CheckInQuestion?
    /// The energy question as shown. Recorded also when energy was left blank (asked, not answered); nil = not recorded.
    public let energyQuestion: CheckInQuestion?
    /// What Home's picture showed when the check-in was opened; nil = not recorded (older check-ins, or no picture was known).
    public let exposure: CheckInExposure?
    /// What the person had just been doing (`CheckInContext`); nil = not recorded (older check-ins, or no reader was given).
    public let context: CheckInContext?

    public init(
        id: String, recordedAt: Date, timezoneOffset: TimeInterval, slot: CheckInSlot, feel: Int, energy: Int?, entry: CheckInEntry,
        feelQuestion: CheckInQuestion? = nil, energyQuestion: CheckInQuestion? = nil, exposure: CheckInExposure? = nil,
        context: CheckInContext? = nil
    ) {
        self.id = id
        self.recordedAt = recordedAt
        self.timezoneOffset = timezoneOffset
        self.slot = slot
        self.feel = feel
        self.energy = energy
        self.entry = entry
        self.feelQuestion = feelQuestion
        self.energyQuestion = energyQuestion
        self.exposure = exposure
        self.context = context
    }
}
