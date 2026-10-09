import Foundation

/// AR(1) 阈值校准的结果备忘（审查第二波 A 组）。
///
/// `ARCalibrator.calibrate` 在种子、模拟条数、路径长度、k、目标 ARL0 固定时是 φ（裁剪后）的纯函数：同一组正态数、同一取数
/// 顺序，只有 AR 组合随 φ 变。一次校准要生成约 481 万个正态数（生产预算 10⁴ × 481），而「正常的一天就是一次全量重放」，
/// 历史不变时重放里每一次旧校准的 φ 都与上次逐位相同——备忘让这些校准直接取回上次的结果，逐位相同。
///
/// - 键：`configuration`（五个输入，Double 按比特比较，外加 `ModelEngine.version`）+ 裁剪后 φ 的 `bitPattern`。配置一变
///   （换种子、换预算、引擎升版本），旧条目整体作废。引擎版本进键是因为校准算法本身（二分区间与次数、正态数生成、AR 递推）
///   不在五个输入里：改了它们必然改变数值结果、按规格 11.1 升版本，持久化的备忘不能把旧算法的阈值带进新版本的全量重放。
/// - **不进 `EngineSnapshot`**：备忘的内容取决于调用历史（增量路径与全量路径见过的 φ 不同），放进快照会让两条路径的
///   快照不再相等。调用方另存（Ingestion 持久化）；丢了只是重算，结果不变。
/// - 条目只增不删：每次校准最多一条（约 40 B），三年约 35 条；改标让残差序列变化时新 φ 另记一条，旧的无害。
public struct CalibrationMemo: Sendable, Equatable {

    /// 备忘成立的前提：`calibrate` 除 φ 外的全部输入，加上算出结果的引擎版本。Double 分量按比特比较（`0.0` 与 `-0.0`、
    /// 不同的 NaN 都算不同）。
    public struct Configuration: Sendable, Equatable, Codable {
        public let seed: UInt64
        public let simulations: Int
        public let maxLength: Int
        public let k: Double
        public let targetARL0: Double
        /// 算出这些结果的 `ModelEngine.version`。校准算法的其余部分（二分区间与次数、正态数生成）是编译期常量，
        /// 改动它们按规格 11.1 升版本；版本进键，升级后的全量重放就不会取回旧算法的阈值。
        public let engineVersion: String

        public init(
            seed: UInt64, simulations: Int, maxLength: Int, k: Double, targetARL0: Double,
            engineVersion: String = ModelEngine.version
        ) {
            self.seed = seed
            self.simulations = simulations
            self.maxLength = maxLength
            self.k = k
            self.targetARL0 = targetARL0
            self.engineVersion = engineVersion
        }

        public static func == (lhs: Configuration, rhs: Configuration) -> Bool {
            lhs.seed == rhs.seed
                && lhs.simulations == rhs.simulations
                && lhs.maxLength == rhs.maxLength
                && lhs.k.bitPattern == rhs.k.bitPattern
                && lhs.targetARL0.bitPattern == rhs.targetARL0.bitPattern
                && lhs.engineVersion == rhs.engineVersion
        }
    }

    /// 当前条目所属的配置；空备忘为 nil。
    public private(set) var configuration: Configuration?
    /// 裁剪后 φ 的 `bitPattern` → 结果（`result.phi` 就是那个 φ）。
    private(set) var results: [UInt64: ARCalibrationResult]
    /// 边际 SD ≠ 1 的结果（阶段 7 Task 10，`ARCalibrator.calibrate(phi:marginalSD:…)`）：键 = (φ, σ) 的位模式。
    /// 单位方差的结果只在 `results`，两张表互不相干；块自助法不进备忘（它是整条残差序列的函数）。
    private(set) var scaledResults: [ScaledKey: ARCalibrationResult]

    struct ScaledKey: Hashable, Sendable {
        let phi: UInt64
        let marginalSD: UInt64
    }

    /// 空备忘。
    public init() {
        configuration = nil
        results = [:]
        scaledResults = [:]
    }

    /// 条目数（两张表之和）。
    public var count: Int { results.count + scaledResults.count }

    /// 配置相同且记过这个 φ（裁剪后，按比特）时返回上次的结果。
    func result(forClampedPhi phi: Double, configuration: Configuration) -> ARCalibrationResult? {
        guard self.configuration == configuration else { return nil }
        return results[phi.bitPattern]
    }

    /// 同上，边际 SD 版。
    func result(forClampedPhi phi: Double, marginalSD: Double, configuration: Configuration) -> ARCalibrationResult? {
        guard self.configuration == configuration else { return nil }
        return scaledResults[ScaledKey(phi: phi.bitPattern, marginalSD: marginalSD.bitPattern)]
    }

    /// 记一条。配置与现有条目不同时先清空（旧配置下的结果对新配置不成立）。
    mutating func record(_ result: ARCalibrationResult, configuration: Configuration) {
        adopt(configuration)
        results[result.phi.bitPattern] = result
    }

    /// 记一条边际 SD 的结果。
    mutating func record(_ result: ARCalibrationResult, marginalSD: Double, configuration: Configuration) {
        adopt(configuration)
        scaledResults[ScaledKey(phi: result.phi.bitPattern, marginalSD: marginalSD.bitPattern)] = result
    }

    private mutating func adopt(_ configuration: Configuration) {
        if self.configuration != configuration {
            self.configuration = configuration
            results = [:]
            scaledResults = [:]
        }
    }
}

// MARK: - Codable

/// JSON 形状：`{"configuration": {...}, "results": [ARCalibrationResult, ...]}`，结果按 φ 的比特升序排列（同一备忘编出同一串字节）；
/// 解码时由每条结果自己的 `phi` 重建键。
///
/// 阶段 7 Task 10：边际 SD ≠ 1 的结果放在可选键 `scaled`（每条结果自带 `marginalSD`，解码时由 (phi, marginalSD) 重建键），
/// 按 (φ 位模式, σ 位模式) 升序；没有这类结果时不写键，JSON 与改动前逐字节相同。
extension CalibrationMemo: Codable {
    private enum CodingKeys: String, CodingKey {
        case configuration
        case results
        case scaled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        configuration = try container.decodeIfPresent(Configuration.self, forKey: .configuration)
        let list = try container.decode([ARCalibrationResult].self, forKey: .results)
        var results: [UInt64: ARCalibrationResult] = [:]
        for result in list {
            results[result.phi.bitPattern] = result
        }
        self.results = results
        var scaledResults: [ScaledKey: ARCalibrationResult] = [:]
        for result in try container.decodeIfPresent([ARCalibrationResult].self, forKey: .scaled) ?? [] {
            guard let sd = result.marginalSD else { continue }
            scaledResults[ScaledKey(phi: result.phi.bitPattern, marginalSD: sd.bitPattern)] = result
        }
        self.scaledResults = scaledResults
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(configuration, forKey: .configuration)
        let ordered = results.keys.sorted().compactMap { results[$0] }
        try container.encode(ordered, forKey: .results)
        if !scaledResults.isEmpty {
            let keys = scaledResults.keys.sorted { ($0.phi, $0.marginalSD) < ($1.phi, $1.marginalSD) }
            try container.encode(keys.compactMap { scaledResults[$0] }, forKey: .scaled)
        }
    }
}
