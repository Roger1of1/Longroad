import Foundation

/// Apple 设备测量层的参数（阶段 7 车道 I Task 29）。读数 = 合成人群的潜在夜间生理（`PhysiologyModel` 的 `.appleWatch` 口径：RHR 不取整、
/// 不套 WHOOP 的缺失）+ 人内设备偏移 + 逐夜设备噪声；缺失按 Apple 自己的戴表与机型。
///
/// 证据等级（`docs/research/2026-09-26-apple-watch-only.md`）：[H] Apple 文档、[M] 多源二手、[L] 单一来源或假设。标 [L] 的值是假设，T33 的预注册与实机第 36–42 项
/// 会检验它们对结论的影响；不作为产品参数。
enum AppleMeasurementParameters {

    /// 机型占比（假设 [L]）：Series 12 刚上市，存量以 Series 8–11 为主。
    static let deviceShares: [(AppleDeviceClass, Double)] = [(.series12, 0.30), (.series8to11, 0.55), (.se, 0.15)]

    /// 每人夜里戴表的比例，[下, 上) 均匀（假设 [L]：夜里充电的习惯因人而异，均值约 0.79）。
    static let wearRate = 0.60..<0.97

    /// 睡眠 RHR：人内设备偏移 SD（bpm，相对 WHOOP 的睡眠 RHR；假设 [L]）与逐夜设备噪声 SD（Series 12 心率每 5 秒 → 更稳，[M]/[L]）。
    static let sleepRHROffsetSD = 1.5
    static let sleepRHRNoiseSD: [AppleDeviceClass: Double] = [.series12: 1.0, .series8to11: 1.5, .se: 1.5]

    /// ln RMSSD（Series 12）的逐夜设备噪声 SD（假设 [L]：介于 WHOOP 与 SDNN 之间）；每夜样本数 [下, 上] 均匀。
    static let lnRMSSDNoiseSD = 0.12
    static let rmssdSamplesPerNight = 8...20

    /// ln SDNN = 斜率 × 潜在 ln RMSSD + 截距 + 噪声（MAPE 约 29% [M] 对应的量级）；每夜样本数按机型。
    static let lnSDNNSlope = 0.9
    static let lnSDNNIntercept = 0.3
    static let lnSDNNNoiseSD = 0.30
    static let sdnnSamplesPerNight: [AppleDeviceClass: ClosedRange<Int>] = [.series12: 20...40, .series8to11: 1...6, .se: 1...6]

    /// 呼吸率逐夜噪声 SD（rpm；没有 PSG 验证 [L]）。
    static let respiratoryNoiseSD = 0.8

    /// 腕温：人内偏移 SD 与逐夜噪声 SD（°C）；前这么多个戴表夜没有值（Health app 约 5 夜后才显示偏差 [M]）。
    static let wristTemperatureOffsetSD = 0.3
    static let wristTemperatureNoiseSD = 0.25
    static let wristTemperatureWarmupNights = 5

    /// SpO2：有 SpO2 的机型里第三方读得到的人的比例（美版由 iPhone 计算、可读性未核 [L]）与逐夜噪声 SD（点 [M]）。
    static let spo2ReadableShare = 0.5
    static let spo2NoiseSD = 1.5

    /// 睡眠结构的设备噪声（分钟）与深睡的灵敏度（对 PSG 深睡灵敏度约 50–60% [M]，这里取 0.8 的平均比例）。
    static let totalSleepNoiseSD = 15.0
    static let remNoiseSD = 10.0
    static let deepSleepScale = 0.8
    static let deepSleepNoiseSD = 12.0

    /// 主睡眠区间的心率桶数（算睡眠 RHR 的样本量；只进记录，不进引擎）。
    static let heartBucketsPerNight = 90
}
