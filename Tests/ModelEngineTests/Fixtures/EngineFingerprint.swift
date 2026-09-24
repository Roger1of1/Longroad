import Foundation
import VitalsCore
@testable import ModelEngine

/// 一次重放的数值指纹：逐日输出（数值字段）+ 快照里全部影响计算的状态（不含 engineVersion 字符串本身）的 FNV-1a 64 位散列。
/// JSON 用 `.sortedKeys`，同一工具链下 Double 的十进制表示稳定。`EngineVersionFingerprintTests`（2.0.0 起的无关路径）与
/// `LevelFreezeCapTests`（L = ∞ 与 2.6.0 逐位相同）共用。
///
/// 只收**旧版本就有**的字段，新增的出口与计数不进指纹——它们不是旧数值路径的一部分，放进来会让「数值未变」的证据被字段增减淹没：
/// - 逐日输出不含 `degradations`、SWC 日级字段（`swcRolling7Mean` / `kiviniemiTrigger`）、`cusumGateWithheld`、`discountReselection`；
/// - 确认层状态按 2.6.0 的形状编码（`statistic`、`threshold`、`consecutiveMissing`、`alarmDay`），不含 2.7.0 新增的
///   `positiveStreakDays`（冻结上限的计数，R4-5-1）。2.6.0 的 `CUSUMState` 合成编码恰是这四个键（`alarmDay` 为 nil 时不写），
///   所以投影与整值编码在 2.6.0 上逐字节相同，旧常量照样成立。
enum EngineFingerprint {

    typealias Result = (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])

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
        let band: BandPosition
        let longTermFindings: [LongTermFinding]
        let behaviorFindings: [BehaviorFinding]

        init(_ output: DailyEngineOutput) {
            cycleID = output.cycleID
            dayIndex = output.dayIndex
            activeLayers = output.activeLayers
            labels = output.labels
            features = output.features
            baselineZ = output.baselineZ
            acute = output.acute
            acuteIsYellow = output.acuteIsYellow
            cusumStatistic = output.cusumStatistic
            cusumIsRed = output.cusumIsRed
            band = output.band
            longTermFindings = output.longTermFindings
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

    static func of(_ result: Result) throws -> UInt64 {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var bytes = Data()
        bytes.append(try encoder.encode(result.outputs.map(NumericOutput.init)))
        bytes.append(try encoder.encode(result.snapshot.filters))
        bytes.append(try encoder.encode(CUSUMShape(result.snapshot.cusum)))
        bytes.append(try encoder.encode(result.snapshot.calibration))
        bytes.append(try encoder.encode(result.snapshot.acute))
        bytes.append(try encoder.encode(result.snapshot.swc))
        bytes.append(try encoder.encode(result.snapshot.relabels))
        bytes.append(try encoder.encode(result.snapshot.lastCalibrationDay))
        bytes.append(try encoder.encode(result.snapshot.firstScoredDay))
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in bytes {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }
}
