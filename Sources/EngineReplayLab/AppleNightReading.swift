import Foundation

/// Apple Watch 一夜的读数（阶段 7 车道 I Task 29，`AppleReadingModel`）。只有戴着的夜才有；各通道按机型与缺失可以为 nil。
public struct AppleNightReading: Sendable, Equatable {
    public let sleepRHR: Double
    public let rmssd: Double?
    public let rmssdSampleCount: Int
    public let sdnn: Double
    public let sdnnSampleCount: Int
    public let respiratoryRate: Double
    public let wristTemperature: Double?
    public let spo2: Double?
    /// 睡眠结构（分钟）：设备记下的睡着、REM、深睡。
    public let totalSleepMinutes: Double
    public let remMinutes: Double
    public let deepMinutes: Double
}
