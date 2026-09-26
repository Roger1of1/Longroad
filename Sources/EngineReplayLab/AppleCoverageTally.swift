import Foundation
import VitalsCore

/// Apple 单持队列的覆盖（阶段 7 车道 I Task 29 的 AI 表）：空跑口径下每夜戴没戴、各通道有没有值、打分态与校准夜，按机型可相加。
public struct AppleCoverageTally: Sendable, Equatable {

    public struct Counts: Sendable, Equatable {
        public var users = 0
        public var nights = 0
        public var worn = 0
        public var sleepRHR = 0
        public var rmssd = 0
        public var sdnn = 0
        public var sdnnSamples = 0
        public var wristTemperature = 0
        public var spo2 = 0
        public var scored = 0
        public var calibrating = 0

        public init() {}

        public static func + (lhs: Counts, rhs: Counts) -> Counts {
            var sum = Counts()
            sum.users = lhs.users + rhs.users
            sum.nights = lhs.nights + rhs.nights
            sum.worn = lhs.worn + rhs.worn
            sum.sleepRHR = lhs.sleepRHR + rhs.sleepRHR
            sum.rmssd = lhs.rmssd + rhs.rmssd
            sum.sdnn = lhs.sdnn + rhs.sdnn
            sum.sdnnSamples = lhs.sdnnSamples + rhs.sdnnSamples
            sum.wristTemperature = lhs.wristTemperature + rhs.wristTemperature
            sum.spo2 = lhs.spo2 + rhs.spo2
            sum.scored = lhs.scored + rhs.scored
            sum.calibrating = lhs.calibrating + rhs.calibrating
            return sum
        }
    }

    public var byDevice: [AppleDeviceClass: Counts] = [:]

    public init() {}

    /// 一个用户（空跑口径：没有注入效应）。
    public init(output: AppleRecordAssembler.Output) {
        var counts = Counts()
        counts.users = 1
        counts.nights = output.readings.count
        for reading in output.readings.compactMap({ $0 }) {
            counts.worn += 1
            counts.sleepRHR += 1
            if reading.rmssd != nil { counts.rmssd += 1 }
            counts.sdnn += 1
            counts.sdnnSamples += reading.sdnnSampleCount
            if reading.wristTemperature != nil { counts.wristTemperature += 1 }
            if reading.spo2 != nil { counts.spo2 += 1 }
        }
        for recovery in output.records.recoveries.values {
            if recovery.scoreState.hasScore { counts.scored += 1 }
            if recovery.userCalibrating { counts.calibrating += 1 }
        }
        byDevice = [output.profile.deviceClass: counts]
    }

    public var total: Counts {
        byDevice.keys.sorted().compactMap { byDevice[$0] }.reduce(Counts(), +)
    }

    public static func + (lhs: AppleCoverageTally, rhs: AppleCoverageTally) -> AppleCoverageTally {
        var sum = lhs
        for (device, counts) in rhs.byDevice {
            sum.byDevice[device] = (sum.byDevice[device] ?? Counts()) + counts
        }
        return sum
    }
}
