import Foundation
import ModelEngine

/// 一个合成用户的 Apple 手表档与人内设备常数（阶段 7 车道 I Task 29）。只从 `ReplaySeed.Stream.appleDevice` 取数（R-P7-43：新成分只用新流），
/// 取数次数固定（五个数，不论抽到什么），所以同一个人在任何场景里拿到的都是同一只表。
public struct AppleDeviceProfile: Sendable, Equatable {
    public let deviceClass: AppleDeviceClass
    public let wearRate: Double
    public let sleepRHROffset: Double
    public let wristTemperatureOffset: Double
    /// SpO2 第三方读得到（机型有 SpO2 且抽中「可读」）。
    public let spo2Readable: Bool

    public static func sample(user: SyntheticUser) -> AppleDeviceProfile {
        typealias P = AppleMeasurementParameters
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .appleDevice
        ))
        let pick = g.uniform(0, 1)
        var cumulative = 0.0
        var deviceClass = AppleDeviceClass.series8to11
        for (candidate, share) in P.deviceShares {
            cumulative += share
            if pick < cumulative {
                deviceClass = candidate
                break
            }
        }
        let wearRate = g.uniform(P.wearRate.lowerBound, P.wearRate.upperBound)
        let rhrOffset = g.normal(mean: 0, sd: P.sleepRHROffsetSD)
        let temperatureOffset = g.normal(mean: 0, sd: P.wristTemperatureOffsetSD)
        let readable = g.bernoulli(P.spo2ReadableShare)
        return AppleDeviceProfile(
            deviceClass: deviceClass, wearRate: wearRate, sleepRHROffset: rhrOffset,
            wristTemperatureOffset: temperatureOffset, spo2Readable: deviceClass.hasSpO2 && readable
        )
    }
}
