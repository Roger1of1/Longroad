import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// CY-1's lab check (`TemperatureOvulationShadow`, design note `docs/plans/2026-11-02-cy1-temperature-ovulation-shadow.md`): on
/// the lab's synthetic cycles the detector finds a known injected shift and never takes an injected fever for one; on the lab's
/// own women (much noisier nights) it is right on average, loses many shifts to the fever guard, and rarely lets an infection
/// through. Nothing in the lab changes: no scenario, data variant, random stream, tally or report section; these tests only read
/// the lab's cycle model (`BullCycleModel`), its luteal ramp (`LifePlanner.lutealWeight`), its infection shape and schedule
/// (`AcuteCluster`, `EffectSchedule`) and, for the population preview, its synthetic women and Apple Watch readings.
@Suite("CY-1 lab check: the temperature shift on the lab's synthetic cycles")
struct TemperatureOvulationLabTests {

    typealias Shadow = TemperatureOvulationShadow

    /// Bull et al. 2019-like natural cycles (follicular 16 ± 4 days, luteal 12.5 ± 1.5, about 5% anovulatory): 300 cycles' worth.
    private static let profile = ReproductiveProfile(
        kind: .natural, logging: .untracked, meanFollicularDays: 16, meanLutealDays: 12.5, follicularSD: 4, lutealSD: 1.5
    )
    private static let days = 28 * 300

    private static func bullCycles() -> [MenstrualCycle] {
        var g = SeededGenerator(seed: 20_261_102)
        return BullCycleModel.cycles(days: days, profile: profile, generator: &g)
            .filter { $0.start >= 0 && $0.nextStart <= days }
    }

    /// One cycle's nights: 33.5 °C + 0.3 °C × the lab's luteal weight (it ramps over three nights from ovulation) + noise of
    /// `temperatureSD`; 55 bpm + 2 bpm × the weight + 1 bpm noise; plus `fever` (0.5 °C, 6 bpm at full strength).
    private static func nights(
        _ cycle: MenstrualCycle, cycles: [MenstrualCycle], temperatureSD: Double, fever: AcuteCluster?, noise: inout SeededGenerator
    ) -> [Shadow.Night] {
        (0..<cycle.length).map { day in
            let night = cycle.start + day
            let weight = LifePlanner.lutealWeight(night: night, cycles: cycles)
            let illness = fever?.shape(atNight: night) ?? 0
            let temperature = 33.5 + 0.3 * weight + temperatureSD * noise.nextGaussian() + 0.5 * illness
            let rhr = 55 + 2 * weight + noise.nextGaussian() + 6 * illness
            return Shadow.Night(day: day, temperature: temperature, sleepRHR: rhr)
        }
    }

    @Test("Bull cycles with a 0.3 °C luteal shift and quiet nights: found in at least 85% of ovulatory cycles, mostly within two nights after ovulation; never in an anovulatory one")
    func findsTheInjectedShift() {
        let cycles = Self.bullCycles()
        var noise = SeededGenerator(seed: 7)
        var ovulatory = 0
        var found = 0
        var onTime = 0
        var anovulatory = 0
        var falseShifts = 0
        for cycle in cycles {
            let detection = Shadow.detect(
                nights: Self.nights(cycle, cycles: cycles, temperatureSD: 0.05, fever: nil, noise: &noise), length: cycle.length,
                expectedLength: 28
            )
            if cycle.isOvulatory {
                ovulatory += 1
                guard let shift = detection.shift else { continue }
                found += 1
                // The ramp reaches +0.2 °C on the night after ovulation: the first high night is ovulation + 1 or + 2.
                if (0...2).contains(shift.day - cycle.ovulationDay) { onTime += 1 }
            } else {
                anovulatory += 1
                if detection.shift != nil { falseShifts += 1 }
            }
        }
        #expect(ovulatory > 250 && anovulatory > 10)
        #expect(Double(found) >= 0.85 * Double(ovulatory), "found \(found) of \(ovulatory)")
        #expect(Double(onTime) >= 0.7 * Double(found), "on time \(onTime) of \(found)")
        #expect(falseShifts == 0)
    }

    @Test("A follicular infection (the lab's shape: 5 nights, +0.5 °C, +6 bpm at the peak) is never taken for the shift, at nightly noise of 0.05, 0.1 or 0.2 °C")
    func neverTakesTheInjectedFever() {
        let cycles = Self.bullCycles()
        for temperatureSD in [0.05, 0.1, 0.2] {
            var noise = SeededGenerator(seed: 11)
            var fevers = 0
            var rejected = 0
            for cycle in cycles where cycle.ovulationDay >= 12 {
                // Nine nights before ovulation in ovulatory cycles; on cycle day 10 in anovulatory ones.
                let first = cycle.start + (cycle.isOvulatory ? cycle.ovulationDay - 9 : 9)
                let fever = AcuteCluster(
                    kind: .infection, startNight: first, nights: 5, peakRHR: 6, peakRespiratoryRate: 1, peakSkinTemp: 0.5,
                    peakLnRMSSDDrop: 0.2
                )
                let detection = Shadow.detect(
                    nights: Self.nights(cycle, cycles: cycles, temperatureSD: temperatureSD, fever: fever, noise: &noise),
                    length: cycle.length, expectedLength: 28
                )
                fevers += 1
                if detection.feverRejected > 0 { rejected += 1 }
                if let shift = detection.shift {
                    #expect(!(fever.startNight...fever.lastNight).contains(cycle.start + shift.day), "SD \(temperatureSD)")
                }
            }
            #expect(fevers > 200)
            #expect(rejected > 0)
        }
    }

    /// The lab's population, for the design note's preview: 20 naturally cycling women of the phase 7 population (seed 20260923,
    /// two years each), WHOOP-format skin temperature and the lab's Apple Watch readings (wear, models without wrist temperature,
    /// the five-night warm-up), the guard as lr-inspect applies it (`guardBound(before:)` from each woman's earlier cycles). It
    /// asserts only what the preview's reading rests on; the counts it prints in a failure message are the preview's numbers.
    @Test("The lab population: shifts found in ovulatory cycles centre one night after ovulation, more often than in anovulatory ones; the guard costs detections")
    func labPopulationPreview() {
        var tally: [String: Int] = [:]
        var errors: [String: [Int]] = [:]
        for user in Self.naturalWomen(count: 20) {
            let observations = PhysiologyModel.observe(user: user, effects: [])
            let apple = AppleReadingModel.readings(
                user: user, observations: observations, effects: [], profile: AppleDeviceProfile.sample(user: user)
            )
            let expected = Int((user.traits.reproductive?.meanCycleDays ?? 28).rounded())
            for source in ["whoop", "apple"] {
                var earlier: [Shadow.CycleRHR] = []
                for cycle in user.cycles where cycle.start >= 0 && cycle.nextStart <= user.nights.count {
                    let nights = (0..<cycle.length).map { day -> Shadow.Night in
                        let night = cycle.start + day
                        return source == "whoop"
                            ? Shadow.Night(day: day, temperature: observations[night].skinTemp, sleepRHR: observations[night].restingHeartRate)
                            : Shadow.Night(day: day, temperature: apple[night]?.wristTemperature, sleepRHR: apple[night]?.sleepRHR)
                    }
                    let bound = Shadow.guardBound(before: earlier)
                    earlier.append(Shadow.CycleRHR(length: cycle.length, nights: nights))
                    let kind = "\(source).\(cycle.isOvulatory ? "ovulatory" : "anovulatory")"
                    tally[kind, default: 0] += 1
                    let guarded = Shadow.detect(nights: nights, length: cycle.length, expectedLength: expected, guardBound: bound)
                    if case .notJudged = guarded.verdict { tally[kind + ".notJudged", default: 0] += 1 }
                    if let shift = guarded.shift {
                        tally[kind + ".found", default: 0] += 1
                        if cycle.isOvulatory { errors[source, default: []].append(shift.day - cycle.ovulationDay) }
                    }
                    let unguarded = Shadow.detect(nights: nights, length: cycle.length, expectedLength: expected, guardBound: .infinity)
                    if unguarded.shift != nil { tally[kind + ".foundWithoutGuard", default: 0] += 1 }
                }
            }
        }
        // The same women with the lab's infections (`EffectSchedule.acute`): the cycles an infection overlaps, and those whose shift
        // night falls inside the infection's nights.
        for user in Self.naturalWomen(count: 20) {
            let effects = EffectSchedule.acute(for: user)
            let infections = effects.compactMap { effect -> AcuteCluster? in
                if case .acute(let cluster) = effect, cluster.kind == .infection { return cluster }
                return nil
            }
            let observations = PhysiologyModel.observe(user: user, effects: effects)
            let apple = AppleReadingModel.readings(
                user: user, observations: observations, effects: effects, profile: AppleDeviceProfile.sample(user: user)
            )
            let expected = Int((user.traits.reproductive?.meanCycleDays ?? 28).rounded())
            for source in ["whoop", "apple"] {
                var earlier: [Shadow.CycleRHR] = []
                for cycle in user.cycles where cycle.start >= 0 && cycle.nextStart <= user.nights.count {
                    let nights = (0..<cycle.length).map { day -> Shadow.Night in
                        let night = cycle.start + day
                        return source == "whoop"
                            ? Shadow.Night(day: day, temperature: observations[night].skinTemp, sleepRHR: observations[night].restingHeartRate)
                            : Shadow.Night(day: day, temperature: apple[night]?.wristTemperature, sleepRHR: apple[night]?.sleepRHR)
                    }
                    let bound = Shadow.guardBound(before: earlier)
                    earlier.append(Shadow.CycleRHR(length: cycle.length, nights: nights))
                    guard let infection = infections.first(where: { $0.startNight < cycle.nextStart && $0.lastNight >= cycle.start })
                    else { continue }
                    tally["\(source).infected", default: 0] += 1
                    let detection = Shadow.detect(nights: nights, length: cycle.length, expectedLength: expected, guardBound: bound)
                    if let shift = detection.shift, (infection.startNight...infection.lastNight).contains(cycle.start + shift.day) {
                        tally["\(source).infected.shiftInside", default: 0] += 1
                    }
                }
            }
        }
        let summary = tally.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        for source in ["whoop", "apple"] {
            let found = tally["\(source).ovulatory.found"] ?? 0
            let cycles = tally["\(source).ovulatory"] ?? 0
            let anovulatoryFound = tally["\(source).anovulatory.found"] ?? 0
            let anovulatory = tally["\(source).anovulatory"] ?? 0
            #expect(cycles > 300 && anovulatory > 20, "\(summary)")
            #expect(Double(found) / Double(cycles) > Double(anovulatoryFound) / Double(anovulatory), "\(summary)")
            #expect((tally["\(source).ovulatory.foundWithoutGuard"] ?? 0) > found, "\(summary)")
            let sorted = (errors[source] ?? []).sorted()
            let median = sorted.isEmpty ? nil : sorted[sorted.count / 2]
            let onTime = sorted.filter { (0...2).contains($0) }.count
            #expect(median.map { (0...2).contains($0) } ?? false, "\(source): median \(String(describing: median)), on time \(onTime); \(summary)")
            // Rare, not never: on the lab's noisy nights an infection can sit under the guard (design note, "Lab check").
            let infected = tally["\(source).infected"] ?? 0
            #expect(infected > 50, "\(summary)")
            #expect(Double(tally["\(source).infected.shiftInside"] ?? 0) < 0.05 * Double(infected), "\(summary)")
        }
    }

    /// The first `count` women of the phase 7 population with natural cycle physiology (as `BullCycleTests`).
    private static func naturalWomen(count: Int) -> [SyntheticUser] {
        var found: [SyntheticUser] = []
        var index = 0
        while found.count < count, index < 400 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 700...700)
            if let kind = user.traits.reproductive?.kind, kind == .natural || kind == .intrauterineCopper {
                found.append(user)
            }
            index += 1
        }
        return found
    }
}
