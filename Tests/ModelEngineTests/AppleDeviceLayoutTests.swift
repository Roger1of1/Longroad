import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 车道 I T33a（ModelEngine 2.14.0，预注册见车道 I 计划 T33）：按夜间设备的结构修正。Apple Watch 档案的 ln rMSSD 与睡眠 RHR
/// 回归块两列（没有 strain）、慢波 HRV 规则只对 WHOOP；WHOOP 档案逐位不变（`EngineVersionFingerprintTests` 常量未动）。
@Suite("按夜间设备的结构（车道 I T33a，ModelEngine 2.14.0）")
struct AppleDeviceLayoutTests {

    private let whoop = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let female = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: true, menstrualCycleLengthDays: 28)
    private var apple: UserProfile { whoop.with(nightSource: .appleWatch) }

    /// 2.13.0 的合成编码（`UserProfile` 没有 `nightSource` 时的形状）：同一键序、可选项缺省不写。
    private struct LegacyProfile: Codable {
        let sex: Sex
        let ageYears: Double
        let isRegularlyTrained: Bool
        let menstrualCycleLengthDays: Double?
    }

    /// Apple 夜没有 strain（`AppleNightAssembler` 恒 nil），其余字段与合成夹具相同。
    private func rowsWithoutStrain(days: Int, seed: UInt64) -> [FeatureRow] {
        var rows = makeSyntheticRows(days: days, seed: seed)
        for index in rows.indices {
            rows = rows.editing(index) { $0.strain = nil }
        }
        return rows
    }

    @Test("布局：Apple 档案的 ln rMSSD 与睡眠 RHR 回归块两列（维度各少 1，长期层专用滤波器同样少 1，女性的 Fourier 块照加）；其余九个特征不变")
    func layoutDropsTheStrainColumn() throws {
        for profile in [whoop, female] {
            let appleProfile = profile.with(nightSource: .appleWatch)
            for key in FeatureKey.allCases {
                let whoopDimension = FeatureModelSpecs.spec(for: key, profile: profile).stateDimension
                let appleDimension = FeatureModelSpecs.spec(for: key, profile: appleProfile).stateDimension
                let hasRegression = key == .lnRMSSD || key == .sleepRHR
                #expect(appleDimension == (hasRegression ? whoopDimension - 1 : whoopDimension), "\(key) \(profile.sex)")
            }
            let trendWhoop = FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: profile).stateDimension
            let trendApple = FeatureModelSpecs.longTermTrendSpec(for: .lnRMSSD, profile: appleProfile).stateDimension
            #expect(trendApple == trendWhoop - 1)
            // 初始快照的滤波器状态与布局一致（β 先验个数 = 回归块列数，否则 `prior` 的 precondition 会崩）。
            let snapshot = EngineSnapshot.initial(profile: appleProfile, seed: 1, calibrationSimulations: 100)
            for key in [FeatureKey.lnRMSSD, .sleepRHR] {
                let state = try #require(snapshot.filters[key])
                #expect(state.dlm.mean.count == FeatureModelSpecs.spec(for: key, profile: appleProfile).stateDimension)
            }
        }
    }

    @Test("β 先验：Apple = WHOOP 去掉第一列（strain），其余两列逐项相同；WHOOP 的列数与 2.13.0 相同")
    func betaPriorsDropTheStrainColumn() {
        typealias P = EngineParameters.FeatureModel
        for key in [FeatureKey.lnRMSSD, .sleepRHR] {
            let whoopPriors = P.betaPriors(for: key, nightSource: .whoop)
            let applePriors = P.betaPriors(for: key, nightSource: .appleWatch)
            #expect(applePriors.map { $0.mean } == whoopPriors.dropFirst().map { $0.mean })
            #expect(applePriors.map { $0.sd } == whoopPriors.dropFirst().map { $0.sd })
            #expect(applePriors.count == P.regressorCount(for: .appleWatch))
            #expect(P.betaPriors(for: key).map { $0.mean } == whoopPriors.map { $0.mean })
        }
        #expect(P.regressorCount(for: .whoop) == P.regressorCount)
        #expect(P.betaPriors(for: .steps, nightSource: .appleWatch).isEmpty)
    }

    @Test("协变量：没有 strain 的序列上 WHOOP 档案永远未建立；Apple 档案按 TST 与入睡时刻建立两列，与 WHOOP（有 strain 时）的后两列逐位相同，且不读 strain")
    func covariatesWithoutStrain() {
        let withStrain = makeSyntheticRows(days: 60, seed: 11)
        let withoutStrain = rowsWithoutStrain(days: 60, seed: 11)
        let t = 40
        #expect(!CovariateBuilder.regressors(rows: withoutStrain, at: t, profile: whoop).isEstablished)

        let appleRegressors = CovariateBuilder.regressors(rows: withoutStrain, at: t, profile: apple)
        let whoopRegressors = CovariateBuilder.regressors(rows: withStrain, at: t, profile: whoop)
        #expect(appleRegressors.isEstablished && whoopRegressors.isEstablished)
        #expect(appleRegressors.values.count == 2 && whoopRegressors.values.count == 3)
        #expect(Array(whoopRegressors.values.dropFirst()) == appleRegressors.values)
        #expect(Array(whoopRegressors.columnMeans.dropFirst()) == appleRegressors.columnMeans)
        #expect(Array(whoopRegressors.columnVariances.dropFirst()) == appleRegressors.columnVariances)
        #expect(CovariateBuilder.regressors(rows: withStrain, at: t, profile: apple) == appleRegressors)
        // 冷启动：TST 的 60 日窗不足 14 个值时 Apple 同样未建立。
        #expect(!CovariateBuilder.regressors(rows: withoutStrain, at: 10, profile: apple).isEstablished)
    }

    @Test("HRV 噪声倍数：慢波 < 30 分的 ×4 只对 WHOOP；校准夜的 ×4 两种设备都有；慢波充足时两者相同")
    func slowWaveRuleIsWhoopOnly() {
        let row = makeSyntheticRows(days: 1, seed: 5)[0]
        let shortSlowWave = [row].editing(0) { $0.slowWaveTime = 10 * 60 }[0]
        let calibratingWithoutSlowWave = [row].editing(0) {
            $0.slowWaveTime = nil
            $0.isCalibrating = true
        }[0]
        #expect(shortSlowWave.hrvNoiseMultiplier == 4)
        #expect(shortSlowWave.hrvNoiseMultiplier(nightSource: .whoop) == 4)
        #expect(shortSlowWave.hrvNoiseMultiplier(nightSource: .appleWatch) == 1)
        #expect(calibratingWithoutSlowWave.hrvNoiseMultiplier(nightSource: .whoop) == 16)
        #expect(calibratingWithoutSlowWave.hrvNoiseMultiplier(nightSource: .appleWatch) == 4)
        #expect(row.hrvNoiseMultiplier(nightSource: .appleWatch) == 1 && row.hrvNoiseMultiplier == 1)
    }

    @Test("档案编码：WHOOP 与 2.13.0 的合成编码逐字节相同（不写 nightSource）、旧 JSON 解出 .whoop；Apple 往返；两种设备的档案不相等")
    func profileCoding() throws {
        // 键序固定后再比字节：不排序时 JSONEncoder 的键序不保证（macOS 26 的 Foundation 与 Linux 上都会变），比的是「写不写 nightSource」。
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let decoder = JSONDecoder()
        let femaleJSON = try encoder.encode(female)
        let femaleLegacy = try encoder.encode(LegacyProfile(sex: .female, ageYears: 31, isRegularlyTrained: true, menstrualCycleLengthDays: 28))
        #expect(femaleJSON == femaleLegacy)
        let maleJSON = try encoder.encode(whoop)
        let maleLegacy = try encoder.encode(LegacyProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil))
        #expect(maleJSON == maleLegacy)

        let decodedLegacy = try decoder.decode(UserProfile.self, from: femaleLegacy)
        #expect(decodedLegacy == female)
        #expect(decodedLegacy.nightSource == .whoop)

        let appleJSON = try encoder.encode(apple)
        #expect(String(decoding: appleJSON, as: UTF8.self).contains(#""nightSource":"appleWatch""#))
        #expect(try decoder.decode(UserProfile.self, from: appleJSON) == apple)
        #expect(apple != whoop)
        #expect(apple.with(nightSource: .whoop) == whoop)
    }

    @Test("整段重放（没有 strain 的 120 夜）：WHOOP 档案的 ln rMSSD 与睡眠 RHR 从不入滤波；Apple 档案冷启动之后天天入滤波")
    func appleProfileEntersTheFilter() {
        let rows = rowsWithoutStrain(days: 120, seed: 29)
        let whoopRun = EngineRunner.replay(rows: rows, profile: whoop, seed: 20_260_926, calibrationSimulations: 500)
        let appleRun = EngineRunner.replay(rows: rows, profile: apple, seed: 20_260_926, calibrationSimulations: 500)
        let late = 30..<120
        let whoopMissing = late.filter { day in
            whoopRun.outputs[day].degradations.contains { degradation in degradation.key == "regressors.missing" }
        }
        let appleMissing = late.filter { day in
            appleRun.outputs[day].degradations.contains { degradation in degradation.key == "regressors.missing" }
        }
        #expect(whoopMissing.count == late.count)
        #expect(appleMissing.isEmpty)
        for key in [FeatureKey.lnRMSSD, .sleepRHR] {
            let whoopEntered = late.filter { day in whoopRun.outputs[day].features[key]?.standardizedInnovation != nil }
            let appleEntered = late.filter { day in appleRun.outputs[day].features[key]?.standardizedInnovation != nil }
            #expect(whoopEntered.isEmpty, "\(key)")
            #expect(appleEntered.count == late.count, "\(key)")
        }
        #expect(appleRun.snapshot.profile.nightSource == .appleWatch)
    }

    @Test("Apple 档案增量 = 全量：逐日 advance（每 30 天快照 JSON 往返一次）与整段 replay 的输出与快照逐位相同")
    func appleIncrementalEqualsFull() throws {
        let rows = rowsWithoutStrain(days: 100, seed: 17)
        let full = EngineRunner.replay(rows: rows, profile: apple, seed: 20_260_926, calibrationSimulations: 500)
        var snapshot = EngineSnapshot.initial(profile: apple, seed: 20_260_926, calibrationSimulations: 500)
        var outputs: [DailyEngineOutput] = []
        for t in rows.indices {
            if t % 30 == 0 {
                snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(snapshot))
            }
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
        }
        #expect(outputs == full.outputs)
        #expect(snapshot == full.snapshot)
        #expect(snapshot.profile == apple)
    }
}
