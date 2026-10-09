import Foundation

/// 一份 MetricKit 指标载荷里与耗电有关的量（阶段 6 收口，owner 2026-10-08「崩溃和耗电」）：CPU 与 GPU 时间、前后台运行时长、峰值内存、写盘量，
/// 以及本 app 给几段重活打的计时（`WorkSignpost`：回前台结算、后台刷新、HealthKit 观察者唤醒、首次回填）各自的次数与 CPU 时间。
/// 场景画面全天在跑、后台还有 HealthKit 唤醒——这几样是判断「费不费电」的直接证据；系统每天至多交来一份，只存在本机，进脱敏诊断报告，
/// 由本人决定发不发。
///
/// Apple 的 `jsonRepresentation()` 里这些量是带单位的字符串（如 `"52.3 sec"`），格式不保证，这里不解析：`MetricKitAdapter` 在收到载荷时
/// 从类型化的属性取值、换成秒与 MB，合进存档 JSON 的 `jsonKey` 一块；旧载荷没有这一块（摘要里为 nil）。
public struct MetricKitEnergy: Sendable, Equatable {

    /// 存档 JSON 里这一块的键。
    public static let jsonKey = "longroadEnergy"

    public var cpuSeconds: Double?
    public var gpuSeconds: Double?
    public var foregroundSeconds: Double?
    public var backgroundSeconds: Double?
    public var peakMemoryMegabytes: Double?
    public var logicalWritesMegabytes: Double?
    /// 本 app 打的重活计时（名字是代码里的标识；别的名字解析时丢掉）。
    public var signposts: [Signpost] = []

    /// 一段重活在这一天里的次数与累计 CPU 秒。
    public struct Signpost: Sendable, Equatable {
        public let name: String
        public let count: Int
        public let cpuSeconds: Double?

        public init(name: String, count: Int, cpuSeconds: Double?) {
            self.name = name
            self.count = count
            self.cpuSeconds = cpuSeconds
        }
    }

    public init(
        cpuSeconds: Double? = nil, gpuSeconds: Double? = nil, foregroundSeconds: Double? = nil, backgroundSeconds: Double? = nil,
        peakMemoryMegabytes: Double? = nil, logicalWritesMegabytes: Double? = nil, signposts: [Signpost] = []
    ) {
        self.cpuSeconds = cpuSeconds
        self.gpuSeconds = gpuSeconds
        self.foregroundSeconds = foregroundSeconds
        self.backgroundSeconds = backgroundSeconds
        self.peakMemoryMegabytes = peakMemoryMegabytes
        self.logicalWritesMegabytes = logicalWritesMegabytes
        self.signposts = signposts
    }

    /// 从存档 JSON 的那一块解出；不是字典为 nil。数值只认有限、非负的数（布尔与字符串一律不要）；signpost 只留名字像代码标识的
    ///（字母开头、字母数字与 `.` `_` `-`，≤ 64 个字符），次数是整数。
    public init?(json: Any?) {
        guard let block = json as? [String: Any] else { return nil }
        cpuSeconds = Self.number(block["cpuSeconds"])
        gpuSeconds = Self.number(block["gpuSeconds"])
        foregroundSeconds = Self.number(block["foregroundSeconds"])
        backgroundSeconds = Self.number(block["backgroundSeconds"])
        peakMemoryMegabytes = Self.number(block["peakMemoryMegabytes"])
        logicalWritesMegabytes = Self.number(block["logicalWritesMegabytes"])
        signposts = (block["signposts"] as? [Any] ?? []).compactMap { raw in
            guard let entry = raw as? [String: Any], let name = entry["name"] as? String,
                  DiagnosticsReportBuilder.identifier(name) == name,
                  let count = Self.number(entry["count"]), count == count.rounded(.towardZero) else { return nil }
            return Signpost(name: name, count: Int(count), cpuSeconds: Self.number(entry["cpuSeconds"]))
        }
    }

    /// JSON 里的数（`NSNumber`，不是布尔），有限、非负、小于 10⁹。
    static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        guard double.isFinite, double >= 0, double < 1e9 else { return nil }
        return double
    }
}
