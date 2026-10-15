import Foundation
import SceneEngine

// Research-only extension around the unchanged source-revision SceneEngine.
// It does not modify the production engine or establish forecast accuracy.
struct ObservedSleepEvent {
    let episode: SleepEpisode
    let availableAt: Date
}

struct ForecastComponents {
    let s: Double
    let c: Double
    let w: Double
    let e: Double
    let d: Double
    var resistance: Double { s + c + w + e + d }
}

enum NapAwarePrototype {
    // Only finished events available when the forecast is issued may contribute.
    // Undocumented future sleep is treated as wakefulness, a declared assumption.
    static func components(
        at target: Date, issuedAt: Date, inputs: ForecastInputs,
        observedSleep: [ObservedSleepEvent], parameters: ForecastParameters
    ) -> ForecastComponents {
        precondition(target >= issuedAt && issuedAt >= inputs.wakeTime)
        let s0 = TwoProcessModel.homeostaticAtWake(inputs: inputs, parameters: parameters)
        let original = TwoProcessModel.components(at: target, inputs: inputs, s0: s0, parameters: parameters)
        var known: [(start: Date, end: Date)] = []
        for event in observedSleep {
            guard event.availableAt <= issuedAt, event.episode.end <= issuedAt,
                event.episode.end > event.episode.start, event.episode.end > inputs.wakeTime else { continue }
            known.append((start: max(event.episode.start, inputs.wakeTime), end: event.episode.end))
        }
        known.sort { lhs, rhs in lhs.start == rhs.start ? lhs.end < rhs.end : lhs.start < rhs.start }
        var merged: [(start: Date, end: Date)] = []
        for interval in known {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1].end = max(last.end, interval.end)
            } else {
                merged.append(interval)
            }
        }
        guard !merged.isEmpty else {
            return ForecastComponents(s: original.s, c: original.c, w: original.w, e: original.e, d: original.d)
        }

        var s = s0
        var cursor = inputs.wakeTime
        for interval in merged {
            s = awake(s, seconds: interval.start.timeIntervalSince(cursor), parameters: parameters)
            s *= exp(-interval.end.timeIntervalSince(interval.start) / (parameters.tauDecayHours * 3_600))
            cursor = interval.end
        }
        s = awake(s, seconds: target.timeIntervalSince(cursor), parameters: parameters)
        // Reusing the existing inertia constants is a research assumption.
        // Nap duration/stage-specific inertia requires empirical calibration.
        let napInertia = parameters.w0 * exp(-target.timeIntervalSince(cursor) / (parameters.tauWHours * 3_600))
        return ForecastComponents(s: s, c: original.c, w: max(original.w, napInertia), e: original.e, d: original.d)
    }

    private static func awake(_ s: Double, seconds: Double, parameters: ForecastParameters) -> Double {
        1 - (1 - s) * exp(-max(0, seconds) / (parameters.tauRiseHours * 3_600))
    }
}

let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let wake = Date(timeIntervalSince1970: 100 * 86_400 + 7 * 3_600)
let parameters = ForecastParameters.initial
func inputs(hours: Double) -> ForecastInputs {
    let episodes = (0..<15).reversed().map { offset -> SleepEpisode in
        let end = wake.addingTimeInterval(-Double(offset) * 86_400)
        return SleepEpisode(start: end.addingTimeInterval(-(offset == 0 ? hours : 8) * 3_600), end: end)
    }
    return ForecastInputs(episodes: episodes, wakeTime: wake, habitualWakeSecondsOfDay: 7 * 3_600,
        lastWorkoutEnd: nil, timezoneOffset: 0, usesSteadyStateStart: false)
}

var invariantChecks = 0
for sleepHours in [5.0, 6.0, 7.0, 7.25, 8.0, 9.0] {
    let base = inputs(hours: sleepHours)
    let s0 = TwoProcessModel.homeostaticAtWake(inputs: base, parameters: parameters)
    for minutes in stride(from: 0, through: 16 * 60, by: 5) {
        let t = wake.addingTimeInterval(Double(minutes) * 60)
        let a = TwoProcessModel.components(at: t, inputs: base, s0: s0, parameters: parameters)
        let b = NapAwarePrototype.components(at: t, issuedAt: t, inputs: base, observedSleep: [], parameters: parameters)
        precondition(a.s == b.s && a.c == b.c && a.w == b.w && a.e == b.e && a.d == b.d)
        invariantChecks += 1
    }
}

let base = inputs(hours: 7.25)
let nap = SleepEpisode(start: wake.addingTimeInterval(7 * 3_600), end: wake.addingTimeInterval(7.5 * 3_600))
let delayed = ObservedSleepEvent(episode: nap, availableAt: nap.end.addingTimeInterval(15 * 60))
let future = wake.addingTimeInterval(9 * 3_600)
for issue in [nap.start.addingTimeInterval(-3_600), nap.end.addingTimeInterval(5 * 60)] {
    let a = NapAwarePrototype.components(at: future, issuedAt: issue, inputs: base, observedSleep: [], parameters: parameters)
    let b = NapAwarePrototype.components(at: future, issuedAt: issue, inputs: base, observedSleep: [delayed], parameters: parameters)
    precondition(a.resistance == b.resistance)
    invariantChecks += 1
}

let first = ObservedSleepEvent(episode: nap, availableAt: nap.end)
let second = ObservedSleepEvent(
    episode: SleepEpisode(start: nap.start.addingTimeInterval(600), end: nap.end.addingTimeInterval(600)),
    availableAt: nap.end.addingTimeInterval(600))
let at = wake.addingTimeInterval(10 * 3_600)
let x = NapAwarePrototype.components(at: at, issuedAt: at, inputs: base, observedSleep: [first, second], parameters: parameters)
let y = NapAwarePrototype.components(at: at, issuedAt: at, inputs: base, observedSleep: [second, first, first], parameters: parameters)
precondition(x.resistance == y.resistance)
invariantChecks += 1

var diagnostics: [[String: Any]] = []
for napMinutes in [15.0, 30.0, 60.0, 90.0] {
    let event = SleepEpisode(start: nap.start, end: nap.start.addingTimeInterval(napMinutes * 60))
    let observed = ObservedSleepEvent(episode: event, availableAt: event.end)
    for afterMinutes in [0.0, 5.0, 30.0, 90.0, 180.0] {
        let t = event.end.addingTimeInterval(afterMinutes * 60)
        let original = NapAwarePrototype.components(at: t, issuedAt: t, inputs: base, observedSleep: [], parameters: parameters)
        let proposed = NapAwarePrototype.components(at: t, issuedAt: t, inputs: base, observedSleep: [observed], parameters: parameters)
        precondition((0...1).contains(proposed.s))
        precondition(proposed.c == original.c && proposed.e == original.e && proposed.d == original.d)
        if afterMinutes >= 90 { precondition(proposed.resistance < original.resistance) }
        invariantChecks += 2
        diagnostics.append([
            "nap_minutes": napMinutes, "minutes_after_nap": afterMinutes,
            "current_resistance": original.resistance, "prototype_resistance": proposed.resistance,
            "current_s": original.s, "prototype_s": proposed.s,
            "current_inertia": original.w, "prototype_inertia": proposed.w,
            "resistance_difference": proposed.resistance - original.resistance
        ])
    }
}

let document: [String: Any] = [
    "source_revision": "6e8b368fa853a0823f0fea3c063c356f809edb60",
    "scope": "synthetic structural diagnostics; no observed user outcomes or clinical accuracy claims",
    "prototype_status": "local research extension; production source unchanged",
    "assumptions": ["same exponential S constants as the source engine", "nap inertia reuses source w0 and tauW",
        "only completed sleep events available at issue time", "no unobserved future naps", "debt term unchanged"],
    "invariant_checks_passed": invariantChecks,
    "diagnostics": diagnostics
]
let json = try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys])
try json.write(to: output.appendingPathComponent("nap-aware-prototype-diagnostics.json"))
print("Passed \(invariantChecks) structural checks; exported \(diagnostics.count) nap scenarios.")
