import Foundation
import WhoopClient

/// WHOOP 请求失败后的退避（阶段 5 C 线，裁定 R-P5-C5）：指数退避 + **确定性**的按安装抖动。
///
/// 限额是整个 app 共用的（100 次 / 分、10,000 次 / 天）：一分钟窗口被打满时，所有装机同时收到 429、等同样久，再同时重试，又把下一分钟
/// 打满。抖动让各装机在服务端要求的等待之上各自多等一点、散开。抖动**不用系统随机源**：由安装盐（引擎种子经 SplitMix64 派生，
/// `init(installSeed:)`）与失败序号算出，同一装机同一序号永远同一个值——可测、可复现，装机之间又互不相同。
///
/// - **闸**（`gateDelay`）：第 n 次连续失败（429 或 5xx）后 = max(服务端要求的等待, min(1 h, 60 s · 2^(n−1))) + 抖动，
///   抖动 ∈ [0, min(15 min, 50 % × 前一项))。服务端给的等待（`RateLimitHeaders.rateLimitWait`，已夹在 [1 s, 24 h]）总是被满足。
/// - **原地重试**（`inlineDelay`）：第 k 次原地重试前等 1 s · 2^(k−1) × (1 + 50 % 抖动)。原地重试只给日常结算主路径的 5xx，且至多
///   `maxAttemptsPerCall − 1` 次、只在当日预算还有余量时（`SettlementCoordinator`）。
public struct WhoopBackoff: Sendable, Equatable {
    /// 闸的指数基数：第一次失败后至少等这么久（分钟窗口的长度）。
    public static let gateBase: TimeInterval = 60
    /// 闸的指数部分封顶（服务端要求更久时照服务端）。
    public static let gateCap: TimeInterval = 3_600
    /// 抖动占基础等待的比例上限。
    public static let jitterFraction: Double = 0.5
    /// 抖动的绝对上限（日窗口的等待是小时级，抖动不必跟着放大）。
    public static let jitterCap: TimeInterval = 900
    /// 原地重试的基数。
    public static let inlineRetryBase: TimeInterval = 1
    /// 一次调用至多发几次请求（含第一次）：日常主路径的 5xx 原地重试一次。
    public static let maxAttemptsPerCall = 2
    /// 闸可能关的最长时长：服务端等待的上限（`RateLimitHeaders.maximumWait`，24 h）+ 抖动上限。`gateDelay` 与提前闭闸都在它之内；
    /// 持久化的截止离此刻比它还远，只能是设备时钟拨回过（`WhoopTrafficGovernor` 据此重锚，阶段 5 收口闸）。
    public static let maximumGateClosure: TimeInterval = RateLimitHeaders.maximumWait + jitterCap

    /// 派生安装盐的域常量（"WHOOPBOF"），与引擎的校准随机性去相关。
    static let saltDomain: UInt64 = 0x5748_4F4F_5042_4F46
    private static let gateStream: UInt64 = 1
    private static let inlineStream: UInt64 = 2
    private static let proactiveStream: UInt64 = 3

    /// 安装盐：SplitMix64(引擎种子 ⊕ 域常量)。
    public let salt: UInt64

    /// `installSeed`：本装机持久化的引擎种子（`EngineSeed`，首次生成后不变；导入备份会换回原装机的，抖动随之换，无害）。
    public init(installSeed: UInt64) {
        salt = Self.mix(installSeed ^ Self.saltDomain)
    }

    /// 第 `consecutiveFailures` 次连续失败后闸关多久（见类型注释）。`serverWait` 为 nil = 服务端没要求（5xx）。
    public func gateDelay(consecutiveFailures: Int, serverWait: TimeInterval?) -> TimeInterval {
        let failures = max(1, consecutiveFailures)
        let exponential = min(Self.gateCap, Self.gateBase * Double(1 << min(failures - 1, 20)))
        let base = max(exponential, min(RateLimitHeaders.maximumWait, max(0, serverWait ?? 0)))
        return base + min(Self.jitterCap, base * Self.jitterFraction) * unit(stream: Self.gateStream, index: failures)
    }

    /// 第 `retry` 次原地重试（≥ 1）前等多久（见类型注释）。
    public func inlineDelay(retry: Int) -> TimeInterval {
        let retry = max(1, retry)
        let base = Self.inlineRetryBase * Double(1 << min(retry - 1, 10))
        return base * (1 + Self.jitterFraction * unit(stream: Self.inlineStream, index: retry))
    }

    /// 提前闭闸（成功响应里 `X-RateLimit-Remaining == 0`）在 `reset` 之上加的抖动：[0, min(15 min, 50 % × reset))。
    public func proactiveJitter(reset: TimeInterval) -> TimeInterval {
        min(Self.jitterCap, max(0, reset) * Self.jitterFraction) * unit(stream: Self.proactiveStream, index: 0)
    }

    /// [0, 1) 上的确定值：SplitMix64(盐 + 流 · 黄金比例常数 + 序号) 的高 53 位。
    func unit(stream: UInt64, index: Int) -> Double {
        let bits = Self.mix(salt &+ stream &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(truncatingIfNeeded: index))
        return Double(bits >> 11) * 0x1p-53
    }

    /// SplitMix64 的输出函数（Steele、Lea、Flood 2014；与 `Experiment.ArmRandomizer` 同一族，常数相同）。
    static func mix(_ value: UInt64) -> UInt64 {
        var z = value &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
