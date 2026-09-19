import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("BaselineOptions：按档案的基线选项（阶段 3 Task 2）")
struct BaselineOptionsTests {

    @Test("男性档案 options 不分层不设下限：forProfile 对男性等于 standard，与 2.0.0 行为一致")
    func maleProfileIsStandard() {
        let male = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        #expect(BaselineOptions.forProfile(male) == .standard)
        // 男性带着周期长度（档案层不该出现，但引擎不信任上游）同样不分层、不设下限
        let maleWithLength = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        #expect(BaselineOptions.forProfile(maleWithLength) == .standard)
        #expect(BaselineOptions.standard.skinTempScaleFloor == 0)
        #expect(BaselineOptions.standard.stratifyByLuteal == false)
        #expect(BaselineOptions.standard.channels == Set(AcuteChannel.allCases))
    }

    @Test("女性档案：皮温下限 0.3；有周期长度才分层")
    func femaleProfileOptions() {
        let withCycle = UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
        let options = BaselineOptions.forProfile(withCycle)
        #expect(options.skinTempScaleFloor == EngineParameters.Baseline.femaleSkinTempScaleFloor)
        #expect(options.stratifyByLuteal)
        #expect(options.channels == Set(AcuteChannel.allCases))

        let withoutCycle = UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let noStratify = BaselineOptions.forProfile(withoutCycle)
        #expect(noStratify.skinTempScaleFloor == EngineParameters.Baseline.femaleSkinTempScaleFloor)
        #expect(noStratify.stratifyByLuteal == false)
    }

    @Test("restricted(to:) 只改通道集合，其余两项保留")
    func restrictedKeepsOtherOptions() {
        let female = BaselineOptions(skinTempScaleFloor: 0.3, stratifyByLuteal: true)
        let rhrOnly = female.restricted(to: [.sleepRHR])
        #expect(rhrOnly.channels == [.sleepRHR])
        #expect(rhrOnly.skinTempScaleFloor == 0.3)
        #expect(rhrOnly.stratifyByLuteal)
    }
}
