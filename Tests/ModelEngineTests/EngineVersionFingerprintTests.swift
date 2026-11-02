import Foundation
import Testing
import TestSupport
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
/// 2.7.0（确认层冻结上限 L = 28 天，控制者裁定 R4-5-1）同样不得改动这三条序列：上限只在统计量连续 > 0 超过 28 天时起作用，
/// 这三条序列最长的一段远短于此（每条序列另断言），冻结信号与 2.6.0 逐夜相同。常量未动即是证据。确认层状态新增的
/// `positiveStreakDays` 不进指纹（`EngineFingerprint` 按 2.6.0 的形状编码）；L = ∞ 在长段上与 2.6.0 逐位相同另由 `LevelFreezeCapTests` 钉住。
///
/// 2.8.0（`.regressionOnly` 部分更新改为限制增益的全矩阵 Joseph 形式，控制者裁定 R4-5-2）**改动了这五个常量**：三条序列都有
/// 确认层统计量 > 0 的冻结日，有回归块的 ln rMSSD 与睡眠 RHR 在这些天走 `.regressionOnly`，跨块协方差不再留在先验值，经下一步的
/// 折扣先验进水平（与睡眠 RHR 的斜率）的更新——这正是修法要改的路径，所以常量改为 2.8.0 源码的值（在 2.8.0 源码上跑两次、相同后
/// 钉住；旧值见常量旁的注释）。「只改了这条路径」的证据换成三样：没有回归块的九个特征的逐日输出与滤波器状态与 2.7.0 源码逐位相同
///（`featuresWithoutRegressionMatchTwoPointSeven`，常量在 2.7.0 源码上算出）；DLM 的 `.all` 路径与没有回归块的布局逐位不变、
/// 部分更新的均值与回归子块与 2.7.0 的写法逐位相同（`RegressionOnlyJosephTests`）。前面各版本「常量未动」的论证照旧成立：
/// 它们说的是各自那一版相对前一版没有改动这些序列。
///
/// 2.9.0（规格 12 模型状态损坏兜底：协方差正定进一步的采纳条件、每周状态与回退 / 重新初始化）同样不得改动这五个常量：三条序列上
/// 没有一步被拒（协方差始终正定），兜底从不触发，滤波器状态与逐日输出与 2.8.0 逐位相同。新增的快照字段 `stateGuards` 与输出字段
/// `recalibratingFeatures` 不进指纹（`EngineFingerprint` 只收旧版本就有的字段）。常量未动即是证据；健康序列不触发另由
/// `StateCorruptionFallbackTests` 逐日断言。
///
/// 2.10.0（实地核对 1，裁定 R-F1：SWC 带建立后每天以最近 28 行重算，取代 R-1-4 的每 28 天以 60 日窗）**改动了这五个常量**：
/// 五份指纹都收逐日的 `band` 与快照的 `swc`，而这些序列都过了第 28 天，带的中心从第 29 天起每天都动——这正是裁定要改的，
/// 所以常量改为 2.10.0 源码的值（在 2.10.0 源码上跑两次、相同后钉住；2.9.0 的值见常量旁的注释）。「只改了带」的证据：
/// 不收带的同一份指纹（`EngineFingerprint.withoutSWC`）在五条序列上与 2.9.0 源码逐位相同（`everythingButTheBandMatchesTwoPointNine`，
/// 常量在 2.9.0 源码上算出）——带不进任何别的层（急性、确认、长期、行为、DLM 都不读它）。
///
/// 2.11.0（裁定 R-F2：长期层加 ln rMSSD，专用趋势滤波器）同样不得改动这五个常量与不收带的指纹：这些序列都短于 182 天，长期层没有启用；
/// 专用滤波器不进 `EngineFingerprint` 的快照字段，主滤波器与各层也不读它。常量未动即是证据；长期层启用后的整段（300 天）逐位不变由
/// `LongTermHRVTests.everythingButHRVLongTermMatchesTwoPointTen` 钉住（去掉 ln rMSSD 长期发现后的指纹等于 2.10.0 源码的值）。
///
/// 2.12.0（阶段 7 Task 14，裁定 R-P7-23：协变量统计量已建立而当夜缺列时对缺列做高斯边缘化，不再整条丢掉 HRV / 睡眠 RHR 观测）
/// **改动了一个常量**：`mixed` 的第 100–102 行是占位行，第 103 夜缺 z(strain_{t−1})——2.11.0 在这一夜对 ln rMSSD 与睡眠 RHR 走 `.none`，
/// 新版边缘化后入滤波，这两个 DLM 此后的数值变了，所以整份指纹与它不收带的指纹（`everythingButTheBandMatchesTwoPointNine` 的第三个）
/// 改为 2.12.0 源码的值（跑两次相同后钉住；旧值见常量旁的注释）。平静与感染簇两条序列、两条前 84 行没有缺列夜，常量未动。
/// 「只改了这两个 DLM」的证据：没有回归块的九个特征的指纹未动（`featuresWithoutRegressionMatchTwoPointSeven`）；去掉这两个键的 DLM 与长期发现后，
/// `mixed` 与另一条散着挖掉三列的 240 天序列（男、女档案）的指纹等于 2.11.0 源码的值
///（`CovariateMarginalizationTests.everythingButTheCovariateFiltersMatchesTwoPointEleven`）——急性层、确认层、SWC 带、行为层都不读它们。
///
/// 2.13.0（阶段 7 Task 16，裁定 R-P7-26：坡度档滞回，SWC 状态新增持续带位置、输出新增 `sustainedBand`）同样不得改动这五个常量与不收带的
/// 指纹：持续带只进输出与 `SWCState.sustained`，急性层、确认层、DLM、长期层、行为层与逐日 `band` 都不读它。指纹按旧版本就有的字段
/// 收（SWC 状态按 2.12.0 的形状编码，`EngineFingerprint.SWCShape`；输出不收 `sustainedBand`），常量未动即是证据。持续带本身的规则、
///「(0, 1) 与逐日带位置逐日相同」、增量 = 全量由 `SustainedBandTests` 钉住。
/// 2.14.0（阶段 7 Task 11 第四轮，裁定 R-P7-C12 / C13：急性层采纳 A3 的 4-01——呼吸率 0.3 rpm、男性皮温 0.2 °C、ln rMSSD 0.05 的 z 分母下限与
/// z 基 R1 判据）**改动了这些常量**：指纹收逐日的 `baselineZ`，夹具的呼吸率与皮温 MAD 很小，下限在大多数夜托住分母（这正是要改的）；
/// z 与 R1 判定一变，经 EXOGENOUS 标签、确认层统计量与冻结信号也牵到 DLM。常量改为 2.14.0 源码的值（在 2.14.0 源码上跑两次、相同后钉住；
/// 2.13.0 的值见常量旁的注释）。「只改了急性层的设置」的证据：同一份 2.14.0 源码传 `AcuteTuning.legacy` 时，三条序列的整份指纹等于 2.13.0
/// 的常量（`AcuteTuningParityTests.legacyMatchesPreviousVersion`）；平静序列上生产与 `.legacy` 的 DLM 输出、SWC 带、标签、急性判定与确认层
/// 逐日相同，差别只在被下限托住的 z（`AcuteTuningParityTests.calmSequenceDiffersOnlyInFlooredZ`）；没有回归块的九个特征的指纹未动。
///
/// 2.14.0（阶段 7 车道 I T33a：`UserProfile.nightSource`，Apple Watch 档案的回归块两列、不用慢波 HRV 规则）同样不得改动这五个常量与
/// 不收带的指纹：夹具都是 WHOOP 档案（缺省 `.whoop`），布局、先验、协变量与噪声倍数走的是原来的分支，档案编码不写 `nightSource` 键。
/// 常量未动即是证据；Apple 档案的新路径由 `AppleDeviceLayoutTests` 钉住。
///
/// 第二波优化 A 组起指纹**不含** `degradations` 与 SWC 日级字段：降级键收窄（夜间五键 + `night.unscored`）与 reset 只在
/// 跨阈值当天记，是裁定的事件口径变化，不是数值路径；`swcRolling7Mean` / `kiviniemiTrigger` 是新增的出口。三个常量在
/// a5125f5（按旧口径与 2.0.0 指纹一致的最后一个提交）上按新口径重算后钉住，所以仍是 2.0.0 数值路径的指纹。
///
/// TS-4 (1 November 2026): every constant here is the macOS value, which stays the authority (the history above is about it),
/// with a glibc value beside it (`PlatformFingerprint`) that only guards the Linux check. The Linux values were computed on Linux
/// from the ModelEngine 2.19.0 source, whose macOS values are these. The decisions of these replays are pinned once for both
/// platforms in `CrossPlatformDecisionTests`.
@Suite("ModelEngine 2.14.0 / 2.13.0 / 2.12.0 / 2.11.0 / 2.10.0 / 2.9.0 / 2.8.0 / 2.7.0 / 2.6.0 / 2.5.0 / 2.4.0 / 2.3.0 / 2.2.0 / 2.1.0 与 2.0.0 的无关路径指纹")
struct EngineVersionFingerprintTests {

    // 2.10.0 源码（R-F1）在同一夹具上算出的指纹。改动之前的值留作历史：三条整段序列 2.0.0（a4e5555）起到 2.7.0 一直是
    // 13_929_576_649_651_018_114 / 4_270_701_817_020_126_615 / 11_629_962_737_736_026_912，2.8.0 起到 2.9.0 是
    // 3_070_788_088_657_289_340 / 394_093_981_137_914_203 / 2_992_132_962_309_274_148；两条前 84 行 2.5.0（7610d5b）起到 2.7.0 是
    // 13_082_355_080_442_329_123 / 5_774_045_925_996_528_578，2.8.0 起到 2.9.0 是 13_405_596_530_118_082_108 / 4_387_970_311_405_005_650。
    // 2.13.0（A3 的 4-01）起的值。2.10.0 起到 2.12.0：calm 13_340_903_636_682_895_095、illness 6_882_573_618_201_695_775、
    // calmPrefix 13_720_355_785_339_920_329、mixedPrefix 16_656_338_726_788_645_655；mixed 2.10.0 起到 2.11.0 是 3_426_165_825_820_578_265，
    // 2.12.0（阶段 7 Task 14：第 103 夜缺 z(strain_{t−1}) 的边缘化）是 8_454_866_643_008_992_265。
    private static let calm: UInt64 = PlatformFingerprint.expected(macOS: 3_209_979_491_025_983_985, linux: 3_599_881_840_614_164_656)
    private static let illness: UInt64 = PlatformFingerprint.expected(macOS: 17_093_587_066_806_972_331, linux: 8_276_258_650_138_667_761)
    private static let mixed: UInt64 = PlatformFingerprint.expected(macOS: 7_254_156_095_941_001_169, linux: 16_541_440_923_969_440_498)
    private static let calmPrefix: UInt64 = PlatformFingerprint.expected(macOS: 407_130_381_141_548_706, linux: 13_220_228_376_808_291_565)
    private static let mixedPrefix: UInt64 = PlatformFingerprint.expected(macOS: 7_066_684_904_305_642_976, linux: 9_250_602_960_437_802_116)

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    /// 指纹的口径（哪些字段进、哪些不进）见 `EngineFingerprint`。
    private func fingerprint(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) throws -> UInt64 {
        try EngineFingerprint.of(result)
    }

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    /// 2.7.0 的前提：统计量连续 > 0 的段（红色当夜之后另起一段）都不长过冻结上限，冻结信号与 2.6.0 逐夜相同。
    private func expectNoStreakBeyondCap(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) {
        var streak = 0
        var longest = 0
        for output in result.outputs {
            streak = output.cusumStatistic > 0 ? streak + 1 : 0
            longest = max(longest, streak)
            if output.cusumIsRed { streak = 0 }
        }
        #expect(longest <= EngineParameters.CUSUM.levelFreezeCapDays, "最长一段 \(longest) 天")
    }

    /// 2.8.0 改动常量的前提：序列里有确认层统计量 > 0 的冻结日（有回归块的键当天走 `.regressionOnly`）。
    private func expectFrozenDays(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) {
        #expect(result.outputs.contains { $0.activeLayers.acuteCUSUM && $0.cusumStatistic > 0 })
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
        expectNoStreakBeyondCap(result)
        expectFrozenDays(result)
        let fingerprintValue = try fingerprint(result)
        #expect(fingerprintValue == Self.calm)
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
        expectNoStreakBeyondCap(result)
        expectFrozenDays(result)
        let fingerprintValue = try fingerprint(result)
        #expect(fingerprintValue == Self.illness)
    }

    // MARK: - 2.6.0：选定日之前与 2.5.0 逐位相同

    /// 2.6.0 的 δ_level 重选在首个打分日 + 84 天（这些夹具是第 84 天）第 6 步之后才判定；之前影子只在旁边步进、不碰主滤波器，
    /// R4-4-1 只在硬件更换期（k ≠ 1）起作用。所以截到前 84 行（下标 0…83）的重放与 2.5.0 逐位相同。
    /// 两个常量原是 7610d5b（2.5.0）源码在同一夹具、同一截断上算出的（本任务在 2.5.0 源码上跑出后钉住）；2.8.0 起换成 2.8.0 源码的值
    ///（前 84 行里同样有冻结日，R4-5-2 改了它们的 `.regressionOnly` 路径；旧值见类型开头的常量注释）。
    @Test("2.6.0 在选定日之前与 2.5.0 逐位相同：平静序列与饮酒夜 + 疫苗簇序列各截到前 84 行，指纹等于 2.5.0 的；没有一天带 discountReselection")
    func prefixBeforeReselectionMatchesTwoPointFive() throws {
        let calm = Array(makeSyntheticRows(days: 120, seed: 7)[0..<84])
        let calmResult = replay(calm)
        #expect(calmResult.outputs.allSatisfy { $0.discountReselection == nil })
        #expect(calmResult.snapshot.discountSelection.phase == .collecting)
        expectFrozenDays(calmResult)
        let calmPrint = try fingerprint(calmResult)
        #expect(calmPrint == Self.calmPrefix)

        let mixed = Array(mixedRows()[0..<84])
        let mixedResult = replay(mixed)
        #expect(mixedResult.outputs.allSatisfy { $0.discountReselection == nil })
        expectFrozenDays(mixedResult)
        let mixedPrint = try fingerprint(mixedResult)
        #expect(mixedPrint == Self.mixedPrefix)
    }

    /// 2.6.0 的前提：第 84 天判定过一次，八个重选键全部保持 0.97。
    private func expectReselectionKeptReference(_ result: (snapshot: EngineSnapshot, outputs: [DailyEngineOutput])) throws {
        #expect(result.outputs.compactMap(\.discountReselection).map(\.dayIndex) == [84])
        let reselection = try #require(result.outputs[84].discountReselection)
        #expect(reselection.choices.count == EngineParameters.FeatureModel.reselectedFeatureKeys.count)
        #expect(reselection.choices.values.allSatisfy { $0.chosen == EngineParameters.FeatureModel.levelDiscount })
    }

    // MARK: - 2.10.0：除了带，逐位不变

    /// 2.10.0（R-F1）只改 SWC 带建立之后的重算节奏与窗长；带不进任何别的层。所以五条序列上不收带（逐日 `band`、快照 `swc`）的指纹
    /// 必须与 2.9.0 逐位相同。五个常量是 2.9.0 源码（main 92accfa，改动之前）在同一夹具上算出后钉住的（跑两次相同）。前提另断言：带在这些
    /// 序列上确实每天都重算（快照的 `lastRecomputeDay` 是最后一天），免得常量碰巧不变而前提已失。
    @Test("2.10.0 除了 SWC 带逐位不变：五条序列不收带的指纹等于 2.9.0 源码的值；带在第 28 天之后每天重算")
    func everythingButTheBandMatchesTwoPointNine() throws {
        var illness = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            illness = SyntheticRows.injectingIllnessNight(illness, at: day)
        }
        illness = illness.editing(70) { $0.labels = [.weekend] }
        let calm = makeSyntheticRows(days: 120, seed: 7)
        let mixed = mixedRows()
        var hashes: [UInt64] = []
        for rows in [calm, illness, mixed, Array(calm[0..<84]), Array(mixed[0..<84])] {
            let result = replay(rows)
            #expect(result.snapshot.swc.lastRecomputeDay == rows.count - 1, "\(rows.count) 行")
            hashes.append(try EngineFingerprint.withoutSWC(result))
        }
        let macOS: [UInt64] = [
            // 2.13.0（A3 的 4-01：z 分母下限与 z 基 R1 判据，指纹收 baselineZ）起的值。2.12.0 的值是 13_536_252_355_823_368_879、
            // 12_241_901_915_409_435_345、2_695_727_905_259_063_857（`mixed` 的边缘化，阶段 7 Task 14；2.9.0 源码是 1_923_231_991_704_245_953）、
            // 5_558_821_195_281_172_049、14_747_192_043_055_039_692。
            10_320_919_614_782_363_899, 9_575_156_027_010_512_801, 1_047_886_726_268_602_759,
            5_344_846_711_816_694_110, 5_859_566_243_421_291_383,
        ]
        let linux: [UInt64] = [
            17_281_529_480_341_445_396, 4_003_565_050_903_481_277, 14_528_575_761_001_580_166,
            9_794_598_899_312_671_053, 6_093_317_585_870_301_585,
        ]
        #expect(hashes == PlatformFingerprint.expected(macOS: macOS, linux: linux))
    }

    // MARK: - 2.8.0：没有回归块的特征逐位不变

    /// 2.8.0（R4-5-2）只改 `.regressionOnly` 在有回归块的键（ln rMSSD、睡眠 RHR）上的跨块协方差；其余九个键没有回归块，
    /// `.regressionOnly` 对它们仍是「不更新」，它们的 DLM 也不读那两个键的状态。所以三条序列上这九个键的逐日输出与滤波器状态
    /// 必须与 2.7.0 逐位相同。三个常量是 2.7.0 源码（4f27b38，修法之前）在同一夹具上算出后钉住的。
    @Test("2.8.0 没有回归块的九个特征逐位不变：三条序列上它们的逐日输出与滤波器状态的指纹等于 2.7.0 源码的值")
    func featuresWithoutRegressionMatchTwoPointSeven() throws {
        let covariateKeys = EngineParameters.FeatureModel.covariateFeatureKeys
        #expect(covariateKeys == [.lnRMSSD, .sleepRHR])
        var illness = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            illness = SyntheticRows.injectingIllnessNight(illness, at: day)
        }
        illness = illness.editing(70) { $0.labels = [.weekend] }
        var hashes: [UInt64] = []
        for rows in [makeSyntheticRows(days: 120, seed: 7), illness, mixedRows()] {
            let result = replay(rows)
            #expect(result.outputs.allSatisfy { $0.features.count == FeatureKey.allCases.count })
            hashes.append(try EngineFingerprint.featuresWithoutRegression(result))
        }
        let macOS: [UInt64] = [11_860_290_698_387_217_675, 13_834_849_829_519_863_332, 17_473_035_944_799_756_440]
        let linux: [UInt64] = [10_629_092_868_520_180_824, 8_042_622_209_267_492_822, 3_694_830_083_957_733_385]
        #expect(hashes == PlatformFingerprint.expected(macOS: macOS, linux: linux))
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
        expectNoStreakBeyondCap(result)
        expectFrozenDays(result)
        let fingerprintValue = try fingerprint(result)
        #expect(fingerprintValue == Self.mixed)
    }
}
