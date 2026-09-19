import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 2.1.0 补丁（校准夜不进检测器、女性黄体期分层基线、皮温下限、月经锚点）不得改动无关路径：
/// 男性档案、无校准夜、无 LUTEAL、无锚点的序列，逐日输出与快照状态必须与 2.0.0 逐位相同。
/// 指纹是 2.0.0（commit a4e5555）在同一夹具上算出的 FNV-1a 64 位散列（本文件在 2.0.0 代码上跑两次、
/// 两次相同后钉住；ModelEngine 2.x 任何改变无关路径数值的改动都会在这里翻红）。
@Suite("ModelEngine 2.1.0 与 2.0.0 的无关路径指纹")
struct EngineVersionFingerprintTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    /// 逐日输出 + 快照里全部影响计算的状态（不含 engineVersion 字符串本身）的 FNV-1a 64 位散列。
    /// JSON 用 `.sortedKeys`，同一工具链下 Double 的十进制表示稳定。
    private func fingerprint(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) throws -> UInt64 {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var bytes = Data()
        bytes.append(try encoder.encode(result.outputs))
        bytes.append(try encoder.encode(result.snapshot.filters))
        bytes.append(try encoder.encode(result.snapshot.cusum))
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

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    @Test("2.1.0 与 2.0.0 在平静 120 天男性序列上逐位相同（无校准夜、无 LUTEAL、无锚点）")
    func calmSequenceMatchesTwoPointZero() throws {
        let rows = makeSyntheticRows(days: 120, seed: 7)
        #expect(try fingerprint(replay(rows)) == 16_893_085_144_803_791_042)
    }

    @Test("2.1.0 与 2.0.0 在带 WEEKEND 标签的感染簇序列（80 天）上逐位相同：R0 ×1.5、CUSUM 红、R2 黄的路径未动")
    func illnessSequenceMatchesTwoPointZero() throws {
        var rows = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = rows.editing(70) { $0.labels = [.weekend] }
        #expect(try fingerprint(replay(rows)) == 2_760_455_745_711_184_329)
    }

    @Test("2.1.0 与 2.0.0 在饮酒夜 + 疫苗簇 + 缺失行序列（120 天）上逐位相同：R1 改标、R3 撤销、缺失重置的路径未动")
    func mixedSequenceMatchesTwoPointZero() throws {
        var rows = makeSyntheticRows(days: 120, seed: 11)
        rows = SyntheticRows.injectingDrinkingNight(rows, at: 30)
        for day in 80...81 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = SyntheticRows.replacingWithMissing(rows, at: 100..<103)
        #expect(try fingerprint(replay(rows)) == 9_713_800_161_575_229_842)
    }
}
