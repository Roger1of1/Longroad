import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 2.1.0 补丁（校准夜不进检测器、女性黄体期分层基线、皮温下限、月经锚点）不得改动无关路径：
/// 男性档案、无校准夜、无 LUTEAL、无锚点的序列，逐日输出与快照状态必须与 2.0.0 逐位相同。
/// 指纹是 2.0.0（commit a4e5555）在同一夹具上算出的 FNV-1a 64 位散列（本文件在 2.0.0 代码上跑两次、
/// 两次相同后钉住；ModelEngine 2.x 任何改变无关路径数值的改动都会在这里翻红）。
///
/// 2.2.0（确认层次要通道门、行为层去月份项）同样不得改动这三条序列：它们的红色夜都有呼吸率同向（感染样夜），门是开的；
/// 平静序列从不确认；三条序列的步数与作息平稳，含不含月份项行为层都没有发现。常量未动即是证据。`cusumGateWithheld` 是新增出口，与 SWC 日级字段一样不进指纹。
///
/// 2.3.0（R4 热夜的皮温不算门证据）同样不得改动这三条序列：它们没有一夜被判 R4 热夜（平静夜 |z| < 2；感染样夜 RR_z ≥ 1；
/// 饮酒夜皮温下调），门的证据与 2.2.0 逐夜相同。常量未动即是证据；每条序列另断言没有热夜，免得常量碰巧不变而前提已失。
///
/// 2.4.0（公共假日：WEEKEND ⇔ 次日休息、工作日二值项读 `FeatureRow.isWorkday`）同样不得改动这三条序列：夹具直接构造的行
/// `isWorkday == nil`、标签由夹具给定，走的正是旧规则。常量未动即是证据；另一条断言钉住夹具的行确实没有 `isWorkday`。
///
/// 2.5.0（WHOOP 硬件更换的触发）同样不得改动这三条序列：夹具的行没有 `hardwareChanged`（缺省 false），第 0 步不触发，
/// 滞后基线与 SWC 带的下界是 0。常量未动即是证据；每条序列另断言没有更换行、快照的 `hardwareChangeDays` 为 nil。
///
/// 2.6.0（δ_level 第 12 周重选；R4-4-1 硬件更换的 ×10 只加在水平那一格）：R4-4-1 只在更换期起作用，这些序列没有更换行。
/// 重选在第 84 天判定：两条 120 天序列跨过了它，但在这两条平稳夹具上八个键都保持 0.97（ℓ 的领先都不到 1 nat），换入的是主滤波器
/// 自己，数值路径不变——三个常量未动即是证据；两条长序列另断言第 84 天确实判定过、且全部保持 0.97，免得常量碰巧不变而前提已失。
/// 80 天的感染簇序列到不了第 84 天。「选定日之前与 2.5.0 逐位相同」另由前 84 行的两个 2.5.0 指纹钉住（选中非 0.97 的序列
/// 在第 84 天之后本来就该变，见 `DiscountReselectionTests`）。
///
/// 第二波优化 A 组起指纹**不含** `degradations` 与 SWC 日级字段：降级键收窄（夜间五键 + `night.unscored`）与 reset 只在
/// 跨阈值当天记，是裁定的事件口径变化，不是数值路径；`swcRolling7Mean` / `kiviniemiTrigger` 是新增的出口。三个常量在
/// a5125f5（按旧口径与 2.0.0 指纹一致的最后一个提交）上按新口径重算后钉住，所以仍是 2.0.0 数值路径的指纹。
@Suite("ModelEngine 2.6.0 / 2.5.0 / 2.4.0 / 2.3.0 / 2.2.0 / 2.1.0 与 2.0.0 的无关路径指纹")
struct EngineVersionFingerprintTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    /// 指纹覆盖的逐日输出字段：`DailyEngineOutput` 除 `degradations` 与 SWC 日级字段以外的全部字段，键名相同。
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

    /// 逐日输出（数值字段）+ 快照里全部影响计算的状态（不含 engineVersion 字符串本身）的 FNV-1a 64 位散列。
    /// JSON 用 `.sortedKeys`，同一工具链下 Double 的十进制表示稳定。
    private func fingerprint(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) throws -> UInt64 {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var bytes = Data()
        bytes.append(try encoder.encode(result.outputs.map(NumericOutput.init)))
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
        #expect(rows.allSatisfy { $0.isWorkday == nil })
        #expect(rows.allSatisfy { !$0.hardwareChanged })
        let result = replay(rows)
        #expect(result.snapshot.hardwareChangeDays == nil)
        #expect(result.outputs.allSatisfy { $0.acute != .hotNight })
        try expectReselectionKeptReference(result)
        #expect(try fingerprint(result) == 13_929_576_649_651_018_114)
    }

    @Test("2.1.0 与 2.0.0 在带 WEEKEND 标签的感染簇序列（80 天）上逐位相同：R0 ×1.5、CUSUM 红、R2 黄的路径未动")
    func illnessSequenceMatchesTwoPointZero() throws {
        var rows = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = rows.editing(70) { $0.labels = [.weekend] }
        #expect(rows.allSatisfy { !$0.hardwareChanged })
        let result = replay(rows)
        #expect(result.snapshot.hardwareChangeDays == nil)
        #expect(result.outputs.allSatisfy { $0.acute != .hotNight })
        #expect(try fingerprint(result) == 4_270_701_817_020_126_615)
    }

    // MARK: - 2.6.0：选定日之前与 2.5.0 逐位相同

    /// 2.6.0 的 δ_level 重选在首个打分日 + 84 天（这些夹具是第 84 天）第 6 步之后才判定；之前影子只在旁边步进、不碰主滤波器，
    /// R4-4-1 只在硬件更换期（k ≠ 1）起作用。所以截到前 84 行（下标 0…83）的重放与 2.5.0 逐位相同。
    /// 两个常量是 7610d5b（2.5.0）源码在同一夹具、同一截断上算出的（本任务在 2.5.0 源码上跑出后钉住）。
    @Test("2.6.0 在选定日之前与 2.5.0 逐位相同：平静序列与饮酒夜 + 疫苗簇序列各截到前 84 行，指纹等于 2.5.0 的；没有一天带 discountReselection")
    func prefixBeforeReselectionMatchesTwoPointFive() throws {
        let calm = Array(makeSyntheticRows(days: 120, seed: 7)[0..<84])
        let calmResult = replay(calm)
        #expect(calmResult.outputs.allSatisfy { $0.discountReselection == nil })
        #expect(calmResult.snapshot.discountSelection.phase == .collecting)
        #expect(try fingerprint(calmResult) == 13_082_355_080_442_329_123)

        let mixed = Array(mixedRows()[0..<84])
        let mixedResult = replay(mixed)
        #expect(mixedResult.outputs.allSatisfy { $0.discountReselection == nil })
        #expect(try fingerprint(mixedResult) == 5_774_045_925_996_528_578)
    }

    /// 2.6.0 的前提：第 84 天判定过一次，八个重选键全部保持 0.97。
    private func expectReselectionKeptReference(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) throws {
        #expect(result.outputs.compactMap(\.discountReselection).map(\.dayIndex) == [84])
        let reselection = try #require(result.outputs[84].discountReselection)
        #expect(reselection.choices.count == EngineParameters.FeatureModel.reselectedFeatureKeys.count)
        #expect(reselection.choices.values.allSatisfy { $0.chosen == EngineParameters.FeatureModel.levelDiscount })
    }

    private func mixedRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 120, seed: 11)
        rows = SyntheticRows.injectingDrinkingNight(rows, at: 30)
        for day in 80...81 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        return SyntheticRows.replacingWithMissing(rows, at: 100..<103)
    }

    @Test("2.1.0 与 2.0.0 在饮酒夜 + 疫苗簇 + 缺失行序列（120 天）上逐位相同：R1 改标、R3 撤销、缺失重置的路径未动")
    func mixedSequenceMatchesTwoPointZero() throws {
        var rows = makeSyntheticRows(days: 120, seed: 11)
        rows = SyntheticRows.injectingDrinkingNight(rows, at: 30)
        for day in 80...81 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = SyntheticRows.replacingWithMissing(rows, at: 100..<103)
        #expect(rows.allSatisfy { !$0.hardwareChanged })
        let result = replay(rows)
        #expect(result.snapshot.hardwareChangeDays == nil)
        #expect(result.outputs.allSatisfy { $0.acute != .hotNight })
        try expectReselectionKeptReference(result)
        #expect(try fingerprint(result) == 11_629_962_737_736_026_912)
    }
}
