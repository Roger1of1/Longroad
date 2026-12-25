import Foundation

/// What the day's one line of advice asks for, without its wording.
///
/// ActionEngine writes the day's sentence, and its wordings take turns ("Walk {N} min today", "A {N}-min walk will do"). A surface
/// that has room for one line only, and has to say the state in it as well, needs to know what is asked and not how it was worded:
/// the Home Screen widget starts with the state, so that the sun in its sky is read as energy and not as the weather
/// ("High energy: walk 25 min"; D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, section 3.10 (h)). ActionEngine gives it beside
/// the sentence (`ActionLine.advice`), the scene carries both (`SceneParameters.subtitle`, `SceneParameters.advice`, since SceneEngine
/// 3.15.0), and there is never an advice without its sentence. In VitalsCore because ActionEngine makes it and the widget process,
/// which does not link ActionEngine, reads it.
///
/// **Encoding.** `{"kind": …}`, with the amount under `amount` where the kind has one. A later kind is a new name, and no stored value
/// changes meaning.
public enum DayAdvice: Sendable, Hashable, Codable {
    /// Walk for `minutes` today.
    case walk(minutes: Int)
    /// Be in bed by this minute of the local day (0 = midnight) tonight.
    case bedtime(minuteOfDay: Int)
    /// Be in bed `minutes` earlier than usual tonight.
    case earlierNight(minutes: Int)
    /// No hard effort today.
    case easyDay
    /// Yesterday's advice was taken and did its work: carry on as you are.
    case carryOn
    /// One outdoor cardio session this week.
    case outdoorCardio

    private enum Kind: String, Codable {
        case walk, bedtime, earlierNight, easyDay, carryOn, outdoorCardio
    }

    private enum CodingKeys: String, CodingKey {
        case kind, amount
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .kind) {
        case .walk: self = .walk(minutes: try container.decode(Int.self, forKey: .amount))
        case .bedtime: self = .bedtime(minuteOfDay: try container.decode(Int.self, forKey: .amount))
        case .earlierNight: self = .earlierNight(minutes: try container.decode(Int.self, forKey: .amount))
        case .easyDay: self = .easyDay
        case .carryOn: self = .carryOn
        case .outdoorCardio: self = .outdoorCardio
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .walk(let minutes):
            try container.encode(Kind.walk, forKey: .kind)
            try container.encode(minutes, forKey: .amount)
        case .bedtime(let minuteOfDay):
            try container.encode(Kind.bedtime, forKey: .kind)
            try container.encode(minuteOfDay, forKey: .amount)
        case .earlierNight(let minutes):
            try container.encode(Kind.earlierNight, forKey: .kind)
            try container.encode(minutes, forKey: .amount)
        case .easyDay: try container.encode(Kind.easyDay, forKey: .kind)
        case .carryOn: try container.encode(Kind.carryOn, forKey: .kind)
        case .outdoorCardio: try container.encode(Kind.outdoorCardio, forKey: .kind)
        }
    }
}
