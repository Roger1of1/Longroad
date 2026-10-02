import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 车道 I T33b（裁定 R-P7-I24，预注册见车道 I 计划 T33「T33b 执行口径」）：Apple 档案 L1 的回归块三列（负荷列）。负荷列的 60 日窗没建立的夜
/// 取 0 且算已知、β 不折扣——没有负荷数据的 Apple 用户与两列等价；WHOOP 档案逐位不变（这条规则只在 Apple L1 走）。
@Suite("Apple 白天负荷的回归列（车道 I T33b）")
struct AppleLoadLayoutTests {

    private let whoop = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private var apple: UserProfile { whoop.with(nightSource: .appleWatch) }
    private var appleL1: UserProfile { apple.with(appleLoad: .regressionColumn) }

    private func rows(days: Int, seed: UInt64, load: (Int) -> Double?) -> [FeatureRow] {
        var rows = makeSyntheticRows(days: days, seed: seed)
        for index in rows.indices {
            rows = rows.editing(index) { $0.strain = load(index) }
        }
        return rows
    }

    @Test("布局与先验：L1 三列（第一列 β 中心同 WHOOP strain、SD 加倍，后两列同 T33a）；L0 / L∅ 两列；WHOOP 不看 appleLoad")
    func layoutAndPriors() {
        typealias P = EngineParameters.FeatureModel
        #expect(P.regressorCount(for: .appleWatch, appleLoad: .regressionColumn) == 3)
        #expect(P.regressorCount(for: .appleWatch, appleLoad: .strainSlot) == 2)
        #expect(P.regressorCount(for: .appleWatch) == 2)
        #expect(P.regressorCount(for: .whoop, appleLoad: .regressionColumn) == 3)
        for key in [FeatureKey.lnRMSSD, .sleepRHR] {
            let whoopPriors = P.betaPriors(for: key, nightSource: .whoop)
            let l1 = P.betaPriors(for: key, nightSource: .appleWatch, appleLoad: .regressionColumn)
            #expect(l1.count == 3)
            #expect(l1[0].mean == whoopPriors[0].mean && l1[0].sd == whoopPriors[0].sd * P.appleLoadBetaPriorSDMultiplier)
            #expect(l1.dropFirst().map(\.mean) == whoopPriors.dropFirst().map(\.mean))
            #expect(l1.dropFirst().map(\.sd) == whoopPriors.dropFirst().map(\.sd))
            #expect(P.betaPriors(for: key, nightSource: .whoop, appleLoad: .regressionColumn).map(\.sd) == whoopPriors.map(\.sd))
            let dimension = FeatureModelSpecs.spec(for: key, profile: appleL1).stateDimension
            #expect(dimension == FeatureModelSpecs.spec(for: key, profile: whoop).stateDimension)
            #expect(dimension == FeatureModelSpecs.spec(for: key, profile: apple).stateDimension + 1)
        }
        #expect(EngineParameters.Covariates.appleLoadProduction == .regressionColumn, "第 36 节两组种子都判 L1（ModelEngine 2.19.0）")
    }

    @Test("档案编码：appleLoad 为 .off 时不写键（WHOOP 与之前的 Apple 档案逐字节不变）、旧 JSON 解出 .off；L1 往返；换用法就是换档案")
    func profileCoding() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let plain = try encoder.encode(apple)
        #expect(!String(decoding: plain, as: UTF8.self).contains("appleLoad"))
        #expect(try JSONDecoder().decode(UserProfile.self, from: plain).appleLoad == .off)
        let l1 = try encoder.encode(appleL1)
        #expect(String(decoding: l1, as: UTF8.self).contains("\"appleLoad\":\"regressionColumn\""))
        #expect(try JSONDecoder().decode(UserProfile.self, from: l1) == appleL1)
        #expect(apple != appleL1)
        #expect(appleL1.with(nightSource: .appleWatch).appleLoad == .regressionColumn, "换夜间来源不丢负荷用法")
    }

    @Test("协变量：L1 负荷没建立时第一列取 0、经验方差 0、β 不折扣（frozenColumns = [0]），回归块照 TST 与入睡建立；建立后与 WHOOP 的 strain 列同一算式")
    func covariatesFreezeTheUnestablishedLoad() throws {
        let noLoad = rows(days: 80, seed: 41) { _ in nil }
        let t = 60
        let twoColumns = CovariateBuilder.regressors(rows: noLoad, at: t, profile: apple)
        let frozen = CovariateBuilder.regressors(rows: noLoad, at: t, profile: appleL1)
        #expect(twoColumns.isEstablished && frozen.isEstablished)
        #expect(frozen.values.count == 3 && frozen.values[0] == 0)
        #expect(Array(frozen.values.dropFirst()) == twoColumns.values)
        #expect(frozen.columnVariances[0] == 0 && Array(frozen.columnVariances.dropFirst()) == twoColumns.columnVariances)
        #expect(frozen.frozenColumns == [0])
        #expect(twoColumns.frozenColumns.isEmpty)
        // 冷启动（TST 还没建立）时同样冻结。
        #expect(CovariateBuilder.regressors(rows: noLoad, at: 3, profile: appleL1).frozenColumns == [0])

        let withLoad = rows(days: 80, seed: 41) { 300 + 20 * Double($0 % 7) }
        let established = CovariateBuilder.regressors(rows: withLoad, at: t, profile: appleL1)
        let whoopColumns = CovariateBuilder.regressors(rows: withLoad, at: t, profile: whoop)
        #expect(established.frozenColumns.isEmpty)
        #expect(established.values == whoopColumns.values, "负荷在 strain 槽里，已建立后与 WHOOP 的三列逐位相同")
        #expect(whoopColumns.frozenColumns.isEmpty)
    }

    @Test("DLM：不折扣的列 β 方差不变，其余照常放大；空列表与之前逐位相同")
    func undiscountedColumnKeepsItsVariance() {
        let spec = FeatureModelSpecs.spec(for: .lnRMSSD, profile: appleL1)
        let model = DLMModel(spec: spec)
        let state = FeatureModelSpecs.prior(for: .lnRMSSD, profile: appleL1, warmup: [])
        let loadIndex = model.regressionIndices[0]
        let tstIndex = model.regressionIndices[1]
        let plain = DiscountDLM.discountedPrior(state, model: model, processNoiseMultiplier: 1)
        let explicit = DiscountDLM.discountedPrior(state, model: model, processNoiseMultiplier: 1, undiscountedRegressors: [])
        #expect(plain.R == explicit.R && plain.a == explicit.a)
        let frozen = DiscountDLM.discountedPrior(state, model: model, processNoiseMultiplier: 1, undiscountedRegressors: [0])
        let dim = model.dimension
        let prior = state.covariance
        #expect(frozen.R[loadIndex, loadIndex] == prior[loadIndex * dim + loadIndex])
        #expect(plain.R[loadIndex, loadIndex] > prior[loadIndex * dim + loadIndex])
        #expect(frozen.R[tstIndex, tstIndex] == plain.R[tstIndex, tstIndex])
    }

    @Test("没有负荷数据的 Apple 用户：L1 与两列的输出逐位相同（多出的那一格恒为 0、β 停在先验），快照里负荷列 β 停在先验")
    func withoutLoadL1EqualsTwoColumns() throws {
        let noLoad = rows(days: 150, seed: 29) { _ in nil }
        let twoColumns = EngineRunner.replay(rows: noLoad, profile: apple, seed: 20_261_002, calibrationSimulations: 500)
        let l1 = EngineRunner.replay(rows: noLoad, profile: appleL1, seed: 20_261_002, calibrationSimulations: 500)
        for (a, b) in zip(twoColumns.outputs, l1.outputs) {
            for key in [FeatureKey.lnRMSSD, .sleepRHR] {
                #expect(a.features[key]?.level == b.features[key]?.level, "\(key) \(a.dayIndex)")
                #expect(a.features[key]?.standardizedInnovation == b.features[key]?.standardizedInnovation, "\(key) \(a.dayIndex)")
            }
            #expect(a.cusumStatistic == b.cusumStatistic && a.band == b.band && a.acute == b.acute)
        }
        let state = try #require(l1.snapshot.filters[.lnRMSSD])
        let model = DLMModel(spec: FeatureModelSpecs.spec(for: .lnRMSSD, profile: appleL1))
        let prior = FeatureModelSpecs.prior(for: .lnRMSSD, profile: appleL1, warmup: [])
        let index = model.regressionIndices[0]
        #expect(state.dlm.mean[index] == prior.mean[index])
    }

    @Test("有负荷数据：L1 的负荷 β 被学到（离开先验）；L1 增量 = 全量")
    func withLoadLearnsAndResumes() throws {
        let withLoad = rows(days: 120, seed: 31) { 250 + 30 * Double(($0 * 7) % 11) }
        let full = EngineRunner.replay(rows: withLoad, profile: appleL1, seed: 20_261_003, calibrationSimulations: 500)
        let state = try #require(full.snapshot.filters[.lnRMSSD])
        let model = DLMModel(spec: FeatureModelSpecs.spec(for: .lnRMSSD, profile: appleL1))
        let prior = FeatureModelSpecs.prior(for: .lnRMSSD, profile: appleL1, warmup: [])
        let index = model.regressionIndices[0]
        #expect(state.dlm.mean[index] != prior.mean[index])

        var snapshot = EngineSnapshot.initial(profile: appleL1, seed: 20_261_003, calibrationSimulations: 500)
        var outputs: [DailyEngineOutput] = []
        for t in withLoad.indices {
            if t % 40 == 0 {
                snapshot = try JSONDecoder().decode(EngineSnapshot.self, from: JSONEncoder().encode(snapshot))
            }
            outputs.append(EngineRunner.advance(&snapshot, rows: withLoad, at: t))
        }
        #expect(outputs == full.outputs)
        #expect(snapshot == full.snapshot)
    }
}
