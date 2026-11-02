import Foundation
import ModelEngine

/// 潜在夜间生理 → Apple Watch 的逐夜读数（阶段 7 车道 I Task 29）。噪声只从 `ReplaySeed.Stream.appleReadings` 取，
/// 每夜恰好取 12 个数（不论戴没戴、机型有没有该通道），所以戴表与否、机型不同都不会让后面的夜错位。
///
/// - 戴没戴：抽到的均匀数 < 本人戴表率；急性簇前后强制戴着（与 WHOOP 口径一样：量的是检出，不是缺失）。
/// - 睡眠 RHR：潜在睡眠 RHR（不取整）+ 人内偏移 + 逐夜噪声，保留一位小数（`AppleNightPhysiology` 同口径）。
/// - ln RMSSD（只 Series 12）：潜在 ln rMSSD + 噪声；ln SDNN：斜率 × 潜在 ln rMSSD + 截距 + 噪声（构念不同、更吵）。
/// - 腕温（非 SE）：潜在皮温 + 人内偏移 + 噪声，前 5 个戴表夜没有值；SpO2 只给读得到的人。
/// - `ablation`（车道 I T33c 诊断）：把某样测量换成理想的——每夜都戴、RHR 无噪声、呼吸率无噪声、各机型都有腕温。取数照旧每夜 12 个，
///   所以消融与原口径逐夜成对（同一夜同一组随机数）。
public enum AppleReadingModel {

    public static func readings(
        user: SyntheticUser, observations: [NightObservation], effects: [InjectedEffect], profile: AppleDeviceProfile,
        ablation: AppleAblation = .baseline
    ) -> [AppleNightReading?] {
        typealias P = AppleMeasurementParameters
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .appleReadings
        ))
        let device = profile.deviceClass
        // TS-6 realism variants (`user.realism`): G1's Apple wear, G2's Student-t device noise, G5's 60-minute clamp and V7a's
        // device-noise settings. Without them every value below is production's.
        let realism = user.realism
        let lnRMSSDNoiseSD = realism?.appleLnRMSSDNoiseSD ?? P.lnRMSSDNoiseSD
        let wristTemperatureNoiseSD = realism?.appleWristTemperatureNoiseSD ?? P.wristTemperatureNoiseSD
        let minimumSleep = realism?.sleep == nil ? 180 : RealismModel.minimumSleepMinutes
        let rhrNoise = ablation.quietRHR ? 0 : P.sleepRHRNoiseSD[device] ?? 1.5
        let respiratoryNoise = ablation.quietRespiration ? 0 : P.respiratoryNoiseSD
        let hasWristTemperature = device.hasWristTemperature || ablation.wristTemperatureEverywhere
        let warmupNights = ablation.wristTemperatureEverywhere ? 0 : P.wristTemperatureWarmupNights
        let sdnnCounts = P.sdnnSamplesPerNight[device] ?? 1...6
        var wornSoFar = 0
        return observations.indices.map { night in
            let observation = observations[night]
            let wearDraw = g.uniform(0, 1)
            let rhrZ = g.nextGaussian()
            let drawnRMSSDZ = g.nextGaussian()
            let rmssdCount = g.integer(P.rmssdSamplesPerNight.lowerBound, P.rmssdSamplesPerNight.upperBound)
            let sdnnZ = g.nextGaussian()
            let sdnnCount = g.integer(sdnnCounts.lowerBound, sdnnCounts.upperBound)
            let drawnRespiratoryZ = g.nextGaussian()
            let drawnTemperatureZ = g.nextGaussian()
            let spo2Z = g.nextGaussian()
            let totalSleepZ = g.nextGaussian()
            let remZ = g.nextGaussian()
            let deepZ = g.nextGaussian()
            let tails = realism?.appleTails?[night]
            let rmssdZ = tails.map { RealismModel.tailed(drawnRMSSDZ, scale: $0.lnRMSSD) } ?? drawnRMSSDZ
            let respiratoryZ = tails.map { RealismModel.tailed(drawnRespiratoryZ, scale: $0.respiratory) } ?? drawnRespiratoryZ
            let temperatureZ = tails.map { RealismModel.tailed(drawnTemperatureZ, scale: $0.wristTemperature) } ?? drawnTemperatureZ

            let forced = EffectLoad(effects: effects, night: night).forcesWorn && realism?.forcedWear != false
            if let worn = realism?.appleWorn {
                // G1: the persistent wear process replaces the independent nightly draw (still taken, so nothing else moves).
                guard forced || ablation.fullWear || worn[night] else { return nil }
            } else {
                guard forced || ablation.fullWear || wearDraw < profile.wearRate else { return nil }
            }
            wornSoFar += 1

            let lnRMSSD = log(max(observation.hrvRMSSD, 1))
            let totalSleep = max(minimumSleep, observation.totalSleepMinutes + P.totalSleepNoiseSD * totalSleepZ)
            let temperature = observation.skinTemp.map { $0 + profile.wristTemperatureOffset + wristTemperatureNoiseSD * temperatureZ }
            return AppleNightReading(
                sleepRHR: ((observation.restingHeartRate + profile.sleepRHROffset + rhrNoise * rhrZ) * 10).rounded() / 10,
                rmssd: device.hasRMSSD ? exp(lnRMSSD + lnRMSSDNoiseSD * rmssdZ) : nil,
                rmssdSampleCount: device.hasRMSSD ? rmssdCount : 0,
                sdnn: exp(P.lnSDNNSlope * lnRMSSD + P.lnSDNNIntercept + P.lnSDNNNoiseSD * sdnnZ),
                sdnnSampleCount: sdnnCount,
                respiratoryRate: observation.respiratoryRate + respiratoryNoise * respiratoryZ,
                wristTemperature: hasWristTemperature && wornSoFar > warmupNights ? temperature : nil,
                spo2: profile.spo2Readable ? observation.spo2.map { min(100, $0 + P.spo2NoiseSD * spo2Z) } : nil,
                totalSleepMinutes: totalSleep,
                remMinutes: min(max(0, observation.remMinutes + P.remNoiseSD * remZ), 0.4 * totalSleep),
                deepMinutes: min(max(0, P.deepSleepScale * observation.slowWaveMinutes + P.deepSleepNoiseSD * deepZ), 0.35 * totalSleep)
            )
        }
    }
}
