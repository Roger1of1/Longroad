// The replay lab's synthetic nights as one CSV row per user-night, for tools/replay-realism/realism.py (research TS-6).
//
// Built by tools/replay-realism/dump-synthetic.sh in a scratch SwiftPM package outside the repository, with the repository's
// own EngineReplayLab and the packages it imports linked in. It only calls the generator's public entry points, exactly as the
// lab's null replay does (`ReplayLab.evaluateUser`, `UserReplay.run`): `SyntheticUser.generate`, then `PhysiologyModel.observe`
// with no injected effects, for the WHOOP path (production data variant, integer RHR) and for the Apple Watch path
// (`.appleWatch` variant, then `AppleDeviceProfile.sample` and `AppleReadingModel.readings`), plus `DaytimeHeartModel` for
// Apple's daytime resting heart rate. Nothing here changes what the generator draws: this is a read-only check.
//
// Realism variants (TS-6 preregistration docs/plans/2026-11-02-replay-realism-generator-preregistration.md, section 5):
// `--variant <case>` dumps a realism data variant's null nights instead of production's, through the same entry points
// (`RealismModel.apply` builds the variant person, as `UserReplay.run` does through `SyntheticUser.realized`), at `--levels`
// (`primary`, or `key=level` overrides, `RealismLevels(spec:)`). The WHOOP columns are the variant; `--variant realismWear` and
// `--variant realismAll` also fill the Apple columns with V1a and V7a, every other variant leaves them production's.
// `--mechanisms G1,G2,…` sets the mechanisms of `realismAll` while the gate runs (default: all six, or the gate record's).
//
// Usage: Probe [--preset full|holdout] [--users N] [--variant CASE] [--levels SPEC] [--mechanisms LIST] OUT.csv
import EngineReplayLab
import Foundation
import ModelEngine

let arguments = Array(CommandLine.arguments.dropFirst())

func value(after flag: String) -> String? {
    guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}

guard let output = arguments.last, output.hasSuffix(".csv") else {
    FileHandle.standardError.write(Data(
        "usage: Probe [--preset full|holdout] [--users N] [--variant CASE] [--levels SPEC] [--mechanisms LIST] OUT.csv\n".utf8
    ))
    exit(2)
}

/// The realism variant to dump (nil = production), its levels and the Apple data variant that fills the Apple columns.
var realism: (variant: RealismVariant, data: ReplayScenario.DataVariant, apple: ReplayScenario.DataVariant?)?
var levels = RealismLevels.primary
if let name = value(after: "--variant") {
    let whoopForms: [ReplayScenario.DataVariant] = [
        .realismWear, .realismTails, .realismHRVNoise, .realismSkinTemperature, .realismSleep, .realismSleepWeekend, .realismAll,
    ]
    guard let data = ReplayScenario.DataVariant(rawValue: name), whoopForms.contains(data) else {
        FileHandle.standardError.write(Data(
            "unknown --variant \(name) (one of \(whoopForms.map(\.rawValue).joined(separator: ", ")))\n".utf8
        ))
        exit(2)
    }
    var combined = RealismGateRecord.combinedMechanisms
    if let list = value(after: "--mechanisms") {
        let parsed = list.split(separator: ",").map { RealismMechanism(rawValue: String($0)) }
        guard !parsed.isEmpty, parsed.allSatisfy({ $0 != nil }) else {
            FileHandle.standardError.write(Data("unknown --mechanisms \(list) (G1 … G6, comma-separated)\n".utf8))
            exit(2)
        }
        combined = Set(parsed.compactMap { $0 })
    }
    guard let variant = RealismVariant(data, combined: combined) else { exit(2) }
    let apple: ReplayScenario.DataVariant? = data == .realismWear ? .appleWatchRealismWear : data == .realismAll ? .appleWatchRealismAll : nil
    realism = (variant, data, apple)
}
if let spec = value(after: "--levels") {
    do {
        levels = try RealismLevels(spec: spec)
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(2)
    }
}
if let realism {
    FileHandle.standardError.write(Data(
        "variant \(realism.variant.id) (\(realism.data.rawValue)), mechanisms \(realism.variant.mechanisms.sorted().map(\.rawValue).joined(separator: ",")), levels \(levels)\n".utf8
    ))
}

var configuration: ReplayConfiguration
switch value(after: "--preset") ?? "full" {
case "full": configuration = .full
case "holdout": configuration = .holdout
default:
    FileHandle.standardError.write(Data("unknown preset (full or holdout)\n".utf8))
    exit(2)
}
if let users = value(after: "--users").flatMap(Int.init), users > 0 {
    configuration.usersPerSeed = users
}

/// Days since 1970-01-01 as an ISO date (proleptic Gregorian; Howard Hinnant's civil_from_days).
func isoDate(dayNumber: Int) -> String {
    let z = dayNumber + 719_468
    let era = (z >= 0 ? z : z - 146_096) / 146_097
    let doe = z - era * 146_097
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let day = doy - (153 * mp + 2) / 5 + 1
    let month = mp < 10 ? mp + 3 : mp - 9
    let year = yoe + era * 400 + (month <= 2 ? 1 : 0)
    return String(format: "%04d-%02d-%02d", year, month, day)
}

func number(_ value: Double?, _ digits: Int = 3) -> String {
    guard let value, value.isFinite else { return "" }
    return String(format: "%.\(digits)f", value)
}

/// Minutes after local midnight at the start of the night's evening date (23:30 is 1410, 00:30 the next morning 1470).
func localMinutes(_ date: Date, offsetSeconds: Int, dayNumber: Int) -> Double {
    (date.timeIntervalSince1970 + Double(offsetSeconds)) / 60 - Double(dayNumber) * 1_440
}

let header = [
    "seed", "user", "cohort", "record_status", "sex", "age", "trained", "night", "date", "weekday",
    "whoop_recorded", "whoop_scored", "rhr", "ln_rmssd", "resp", "skin_temp", "onset_min", "wake_min", "tst_min",
    "apple_worn", "apple_device", "apple_rhr", "apple_ln_rmssd", "apple_ln_sdnn", "apple_resp", "apple_wrist_temp",
    "apple_tst_min", "apple_day_rhr",
].joined(separator: ",")

var lines: [String] = [header]
for seed in configuration.populationSeeds {
    for index in 0..<configuration.usersPerSeed {
        let production = SyntheticUser.generate(
            populationSeed: seed, userIndex: index, dayRange: configuration.dayRange, population: configuration.population
        )
        // The variant person (both paths read the same latent person) or the production person.
        let user = realism.map { RealismModel.apply(production, variant: $0.variant, levels: levels) } ?? production
        let traits = user.traits
        let whoop = PhysiologyModel.observe(user: user, effects: [], data: realism?.data ?? .production)
        let appleUser = realism?.apple == nil ? production : user
        let latent = PhysiologyModel.observe(user: appleUser, effects: [], data: realism?.apple ?? .appleWatch)
        let profile = AppleDeviceProfile.sample(user: appleUser)
        let apple = AppleReadingModel.readings(user: appleUser, observations: latent, effects: [], profile: profile)
        let daytime = DaytimeHeartModel.generate(user: user, effects: [], data: .appleWatch)
        for night in user.nights.indices {
            let plan = user.nights[night]
            let observation = whoop[night]
            // What the WHOOP path hands the engine: a recorded night, and RHR / HRV only when the recovery is scored
            // (`RecordAssembler`); skin temperature can be missing on its own.
            let recorded = observation.isRecorded
            let scored = recorded && !observation.isRecoveryUnscored
            let reading = apple[night]
            let fields: [String] = [
                String(seed), String(index), traits.cohort.rawValue, traits.recordStatus.rawValue, traits.sex.rawValue,
                String(traits.ageYears), traits.isRegularlyTrained ? "1" : "0", String(night),
                isoDate(dayNumber: plan.dayNumber), String(plan.nightWeekday),
                recorded ? "1" : "0", scored ? "1" : "0",
                scored ? number(observation.restingHeartRate, 1) : "",
                scored ? number(log(observation.hrvRMSSD), 4) : "",
                recorded ? number(observation.respiratoryRate, 3) : "",
                scored ? number(observation.skinTemp, 3) : "",
                recorded ? number(localMinutes(observation.onset, offsetSeconds: observation.timezoneOffsetSeconds, dayNumber: plan.dayNumber), 1) : "",
                recorded ? number(localMinutes(observation.sleepEnd, offsetSeconds: observation.timezoneOffsetSeconds, dayNumber: plan.dayNumber), 1) : "",
                recorded ? number(observation.totalSleepMinutes, 1) : "",
                reading == nil ? "0" : "1", profile.deviceClass.rawValue,
                number(reading?.sleepRHR, 1),
                number(reading?.rmssd.map { log($0) }, 4),
                number(reading.map { log($0.sdnn) }, 4),
                number(reading?.respiratoryRate, 3),
                number(reading?.wristTemperature, 3),
                number(reading?.totalSleepMinutes, 1),
                number(daytime.appleRestingHeartRate(day: night), 2),
            ]
            lines.append(fields.joined(separator: ","))
        }
    }
}

do {
    try (lines.joined(separator: "\n") + "\n").write(toFile: output, atomically: true, encoding: .utf8)
    print("wrote \(lines.count - 1) user-nights to \(output)")
} catch {
    FileHandle.standardError.write(Data("could not write \(output): \(error)\n".utf8))
    exit(1)
}
