import Foundation
import VitalsCore
@testable import ModelEngine

/// 一次重放的数值指纹：逐日输出（数值字段）+ 快照里全部影响计算的状态（不含 engineVersion 字符串本身）的 FNV-1a 64 位散列。
/// JSON 用 `.sortedKeys`，同一工具链下 Double 的十进制表示稳定。`EngineVersionFingerprintTests`（2.0.0 起的无关路径）与
/// `LevelFreezeCapTests`（L = ∞ 与 2.6.0 的冻结规则相同）共用；`featuresWithoutRegression` 是 2.8.0（R4-5-2）起的九特征指纹。
///
/// 只收**旧版本就有**的字段，新增的出口与计数不进指纹——它们不是旧数值路径的一部分，放进来会让「数值未变」的证据被字段增减淹没：
/// - 逐日输出不含 `degradations`、SWC 日级字段（`swcRolling7Mean` / `kiviniemiTrigger`）、`cusumGateWithheld`、`discountReselection`、
///   `recalibratingFeatures`（2.9.0）；快照不含 `stateGuards`（2.9.0，规格 12 兜底的记录）与 `longTermTrends`（2.11.0，R-F2 的长期层专用
///   趋势滤波器，另有 `longTermTrend` 指纹）；
/// - 确认层状态按 2.6.0 的形状编码（`statistic`、`threshold`、`consecutiveMissing`、`alarmDay`），不含 2.7.0 新增的
///   `positiveStreakDays`（冻结上限的计数，R4-5-1）。2.6.0 的 `CUSUMState` 合成编码恰是这四个键（`alarmDay` 为 nil 时不写），
///   所以投影与整值编码在 2.6.0 上逐字节相同，旧常量照样成立。
/// - SWC 状态按 2.12.0 的形状编码（`bandHalfWidth`、`baselineMean`、`lastRecomputeDay`，nil 不写），不含 2.13.0 新增的持续带位置
///  `sustained`（坡度档滞回，阶段 7 Task 16）；逐日输出也不含 `sustainedBand`。投影与 2.12.0 的合成编码逐字节相同。
/// - 阶段 7 Task 18（2.18.0）追加的两个心肺键（`laterKeys`）一律不收：逐日的 `features` 与长期发现、快照的滤波器里都去掉。它们是新出口，
///   不进任何旧数值路径；去掉之后各常量照旧成立，正是「其余特征逐位不变」的证据。
enum EngineFingerprint {

    typealias Result = (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])

    /// 指纹常量之后追加的特征键（阶段 7 Task 18）。
    static let laterKeys: Set<FeatureKey> = Set(EngineParameters.Cardio.keys)

    /// 指纹覆盖的逐日输出字段，键名与 `DailyEngineOutput` 相同。
    private struct NumericOutput: Encodable {
        let cycleID: CycleID
        let dayIndex: Int
        let activeLayers: ActiveLayers
        let labels: Set<ContextLabel>
        let features: [FeatureKey: FeatureDailyOutput]
        let baselineZ: [AcuteChannel: Double]
        let acute: AcuteVerdict
        let acuteIsYellow: Bool
        let cusumStatistic: Double
        let cusumIsRed: Bool
        /// nil = 不进指纹（`withoutSWC`）；非 nil 时编码与非可选时逐字节相同，`of` 的旧常量照样成立。
        let band: BandPosition?
        let longTermFindings: [LongTermFinding]
        let behaviorFindings: [BehaviorFinding]

        init(
            _ output: DailyEngineOutput, includingBand: Bool = true, excludingLongTermKeys: Set<FeatureKey> = [],
            excludingFeatureKeys: Set<FeatureKey> = []
        ) {
            cycleID = output.cycleID
            dayIndex = output.dayIndex
            activeLayers = output.activeLayers
            labels = output.labels
            features = output.features.filter { !excludingFeatureKeys.contains($0.key) && !EngineFingerprint.laterKeys.contains($0.key) }
            baselineZ = output.baselineZ
            acute = output.acute
            acuteIsYellow = output.acuteIsYellow
            cusumStatistic = output.cusumStatistic
            cusumIsRed = output.cusumIsRed
            band = includingBand ? output.band : nil
            longTermFindings = output.longTermFindings.filter {
                !excludingLongTermKeys.contains($0.key) && !EngineFingerprint.laterKeys.contains($0.key)
            }
            behaviorFindings = output.behaviorFindings
        }
    }

    /// `CUSUMState` 的 2.6.0 形状（见类型说明）。
    private struct CUSUMShape: Encodable {
        let statistic: Double
        let threshold: Double
        let consecutiveMissing: Int
        let alarmDay: Int?

        init(_ state: CUSUMState) {
            statistic = state.statistic
            threshold = state.threshold
            consecutiveMissing = state.consecutiveMissing
            alarmDay = state.alarmDay
        }
    }

    /// `SWCState` 的 2.12.0 形状（见类型说明）。
    private struct SWCShape: Encodable {
        let bandHalfWidth: Double?
        let baselineMean: Double?
        let lastRecomputeDay: Int?

        init(_ state: SWCState) {
            bandHalfWidth = state.bandHalfWidth
            baselineMean = state.baselineMean
            lastRecomputeDay = state.lastRecomputeDay
        }
    }

    /// 没有回归块的九个特征（除 ln rMSSD、睡眠 RHR 外）的逐日输出与滤波器状态的 FNV-1a 64 位散列。ModelEngine 2.8.0（R4-5-2）只改
    /// `.regressionOnly` 在有回归块的键上的跨块协方差；这九个键的 DLM 不读那两个键，所以它们的这份指纹跨 2.7.0 → 2.8.0 应逐位不变。
    /// 冻结信号（确认层统计量 > 0，至多 L 天）决定其中五个 WHOOP 生理特征哪天不更新水平，所以这份指纹同时钉住冻结规则。
    static func featuresWithoutRegression(_ result: Result) throws -> UInt64 {
        let covariateKeys = EngineParameters.FeatureModel.covariateFeatureKeys.union(laterKeys)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var bytes = try encoder.encode(result.outputs.map { $0.features.filter { !covariateKeys.contains($0.key) } })
        bytes.append(try encoder.encode(result.snapshot.filters.filter { !covariateKeys.contains($0.key) }))
        return fnv1a(bytes)
    }

    private static func fnv1a(_ bytes: Data) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in bytes {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }

    static func of(_ result: Result) throws -> UInt64 {
        try fingerprint(result, includingSWC: true)
    }

    /// 同 `of`，但不收 SWC 带（逐日的 `band` 与快照的 `swc`）。ModelEngine 2.10.0（裁定 R-F1）只改带的重算节奏；带不进任何别的层，
    /// 所以这份指纹跨 2.9.0 → 2.10.0 应逐位不变（`EngineVersionFingerprintTests.everythingButTheBandMatchesTwoPointNine`）。
    static func withoutSWC(_ result: Result) throws -> UInt64 {
        try fingerprint(result, includingSWC: false)
    }

    /// 同 `of`，但逐日输出里去掉 `keys` 的长期层发现。ModelEngine 2.11.0（裁定 R-F2）只给长期层加了 ln rMSSD（专用趋势滤波器不进
    /// 本指纹的快照字段），所以去掉 ln rMSSD 的长期发现后，这份指纹跨 2.10.0 → 2.11.0 应逐位不变
    ///（`LongTermHRVTests.everythingButHRVLongTermMatchesTwoPointTen`）。
    static func withoutLongTermFindings(for keys: Set<FeatureKey>, _ result: Result) throws -> UInt64 {
        try fingerprint(result, includingSWC: true, excludingLongTermKeys: keys)
    }

    /// 长期层专用趋势滤波器（R-F2）与它产出的 ln rMSSD 长期发现的指纹：快照的 `longTermTrends` + 逐日的 ln rMSSD 长期发现。
    static func longTermTrend(_ result: Result) throws -> UInt64 {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var bytes = try encoder.encode(result.snapshot.longTermTrends)
        bytes.append(try encoder.encode(result.outputs.map { $0.longTermFindings.filter { $0.key == .lnRMSSD } }))
        return fnv1a(bytes)
    }

    /// 同 `of`，但不收有回归块的两个特征（ln rMSSD、睡眠 RHR）：逐日输出里去掉它们的 `features` 与长期层发现，快照里去掉它们的滤波器。
    /// ModelEngine 阶段 7 Task 14（裁定 R-P7-23，协变量缺失的高斯边缘化）只改这两个键在「协变量缺了一列」那一夜的 DLM 更新；急性层、
    /// 确认层、SWC 带、行为层与其余九个特征都不读这两个 DLM，所以这份指纹跨 2.11.0 → 新版应逐位不变
    ///（`CovariateMarginalizationTests.everythingButTheCovariateFiltersMatchesTwoPointEleven`，常量在 2.11.0 源码上算出）。
    static func withoutCovariateFilters(_ result: Result) throws -> UInt64 {
        let keys = EngineParameters.FeatureModel.covariateFeatureKeys
        return try fingerprint(result, includingSWC: true, excludingLongTermKeys: keys, excludingFeatureKeys: keys)
    }

    private static func fingerprint(
        _ result: Result, includingSWC: Bool, excludingLongTermKeys: Set<FeatureKey> = [],
        excludingFeatureKeys: Set<FeatureKey> = []
    ) throws -> UInt64 {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var bytes = Data()
        bytes.append(try encoder.encode(result.outputs.map {
            NumericOutput(
                $0, includingBand: includingSWC, excludingLongTermKeys: excludingLongTermKeys,
                excludingFeatureKeys: excludingFeatureKeys
            )
        }))
        bytes.append(try encoder.encode(result.snapshot.filters.filter { !excludingFeatureKeys.contains($0.key) && !laterKeys.contains($0.key) }))
        bytes.append(try encoder.encode(CUSUMShape(result.snapshot.cusum)))
        bytes.append(try encoder.encode(result.snapshot.calibration))
        bytes.append(try encoder.encode(result.snapshot.acute))
        if includingSWC {
            bytes.append(try encoder.encode(SWCShape(result.snapshot.swc)))
        }
        bytes.append(try encoder.encode(result.snapshot.relabels))
        bytes.append(try encoder.encode(result.snapshot.lastCalibrationDay))
        bytes.append(try encoder.encode(result.snapshot.firstScoredDay))
        return fnv1a(bytes)
    }
}
