import AppCore
import AppPresentation
import Foundation
import Ingestion
import Testing

/// 设置「You」页（阶段 6 Task 6）：VO2 四种提示与越界回填、RHR 参照的越界与恢复默认、地区、规律训练、档案事实三态。
@Suite("档案设置模型")
@MainActor
struct ProfileSettingsModelTests {

    private static func model(_ settings: FakeSettingsPort, health: FakeHealthAccessPort = FakeHealthAccessPort()) -> ProfileSettingsModel {
        ProfileSettingsModel(settings: settings, health: health)
    }

    @Test("VO2：saved / savedWithoutOffset / cleared / outOfRange 四种提示；outOfRange 回填原值")
    func vo2OutcomesMapToMessages() async {
        let cases: [(VO2CalibrationOutcome, VO2CalibrationMessage)] = [
            (.saved(offset: 3.25), .saved), (.savedWithoutOffset, .savedWithoutOffset), (.cleared, .cleared), (.outOfRange, .outOfRange),
        ]
        for (outcome, message) in cases {
            let settings = FakeSettingsPort()
            settings.profileSettings.vo2MaxCalibration = 47
            settings.vo2Outcome = outcome
            let model = Self.model(settings)
            #expect(model.vo2Input == 47, "输入框从已存的校准值起")
            #expect(!model.canSaveVO2, "没改不能存")
            model.vo2Input = 140
            #expect(model.canSaveVO2)
            await model.saveVO2()
            #expect(model.vo2Message == message)
            #expect(settings.calls == ["applyVO2Calibration"], "VO2 经组合根的校准入口写，不另调 updateProfileSettings")
            let expectedInput: Double = outcome == .outOfRange ? 47 : 140
            #expect(model.vo2Input == expectedInput, "\(outcome)")
            #expect(!model.isSavingVO2)
        }
    }

    @Test("「You」页的两行读已存的值，不读输入框（Field Notebook）：改输入框不动它们，存了才变")
    func savedValuesFollowTheStore() {
        let settings = FakeSettingsPort()
        settings.profileSettings.vo2MaxCalibration = 47
        let model = Self.model(settings)
        #expect(model.savedVO2Calibration == 47)
        #expect(model.savedSleepRHRReference == nil, "没改过 = 按性别的默认")
        model.vo2Input = 52
        model.rhrInput = 55
        #expect(model.savedVO2Calibration == 47 && model.savedSleepRHRReference == nil)
        model.saveRHR()
        #expect(model.savedSleepRHRReference == 55)
        settings.profileSettings.vo2MaxCalibration = nil
        #expect(model.savedVO2Calibration == nil)
    }

    @Test("RHR 参照：越界拒绝并回填；清空 → 恢复默认；范围内 → 存")
    func sleepRHRReferenceValidation() {
        let settings = FakeSettingsPort()
        settings.profileSettings.sleepRHRReferenceOverride = 58
        let model = Self.model(settings)
        #expect(model.rhrInput == 58 && !model.canSaveRHR)

        let range = AppCoreConstants.Settings.sleepRHRReferenceRange
        model.rhrInput = range.upperBound + 1
        #expect(model.canSaveRHR)
        model.saveRHR()
        #expect(model.rhrMessage == .outOfRange)
        #expect(model.rhrInput == 58, "越界回填原值")
        #expect(settings.calls.isEmpty)

        model.rhrInput = range.lowerBound - 1
        model.saveRHR()
        #expect(model.rhrMessage == .outOfRange && settings.calls.isEmpty)

        model.rhrInput = 55
        model.saveRHR()
        #expect(model.rhrMessage == .saved)
        #expect(settings.profileSettings.sleepRHRReferenceOverride == 55)
        #expect(settings.calls == ["updateProfileSettings"])

        model.rhrInput = nil
        model.saveRHR()
        #expect(model.rhrMessage == .resetToDefault)
        #expect(settings.profileSettings.sleepRHRReferenceOverride == nil)
        #expect(settings.calls == ["updateProfileSettings", "updateProfileSettings"])
    }

    @Test("地区：选择写 lifeTableRegion；「跟随设备」写 nil；缺省项显示解析出的区域")
    func regionWritesLifeTableRegion() {
        let settings = FakeSettingsPort()
        let model = Self.model(settings)
        #expect(model.region == nil)

        model.region = "JP"
        #expect(settings.profileSettings.lifeTableRegion == "JP")
        #expect(model.region == "JP")
        #expect(settings.calls == ["updateProfileSettings"])

        model.region = "JP"
        #expect(settings.calls.count == 1, "值没变不写")

        model.region = nil
        #expect(settings.profileSettings.lifeTableRegion == nil)
        #expect(settings.calls.count == 2)

        // 缺省项：设备「地区」（不是语言）在内置表里 → 它；不在 → 世界平均。
        #expect(ProfileSettingsModel.deviceDefaultRegion(locale: Locale(identifier: "en_US")) == "US")
        #expect(ProfileSettingsModel.deviceDefaultRegion(locale: Locale(identifier: "zh_US")) == "US")
        #expect(ProfileSettingsModel.deviceDefaultRegion(locale: Locale(identifier: "ja_JP")) == "JP")
        #expect(ProfileSettingsModel.deviceDefaultRegion(locale: Locale(identifier: "fr_FR")) == "WORLD")
    }

    @Test("训练者开关写 isRegularlyTrained（只改这一项，值没变不写）")
    func regularTrainingToggle() {
        let settings = FakeSettingsPort()
        settings.profileSettings = ProfileSettings(lifeTableRegion: "CN", sleepRHRReferenceOverride: 61)
        let model = Self.model(settings)
        #expect(!model.isRegularlyTrained)

        model.isRegularlyTrained = true
        #expect(settings.profileSettings == ProfileSettings(isRegularlyTrained: true, lifeTableRegion: "CN", sleepRHRReferenceOverride: 61))
        #expect(model.isRegularlyTrained)
        model.isRegularlyTrained = true
        #expect(settings.calls == ["updateProfileSettings"])
        model.isRegularlyTrained = false
        #expect(!settings.profileSettings.isRegularlyTrained)
        #expect(settings.calls.count == 2)
    }

    @Test("档案事实：没读过 → notRead；读过没填 → missing；有值 → 显示（性别、出生年份、经期建模说明）")
    func profileFactsStates() async {
        let notRead = ProfileFactsDisplay(facts: nil)
        #expect(notRead.sex == .notRead && notRead.birthYear == .notRead && notRead.cycle == .notRead)
        #expect(notRead.showsCycle && !notRead.needsHealthDetails && notRead.isEmpty)

        let missing = ProfileFactsDisplay(facts: HealthProfileFacts(sex: nil, dateOfBirth: nil, menstrualCycleLengthDays: nil))
        #expect(missing.sex == .missing && missing.birthYear == .missing && missing.cycle == .notModeled)
        #expect(missing.needsHealthDetails && missing.isEmpty, "refused, or not answered for: neither detail is known")
        // 生日只填了月日、没有年份：仍是没填。
        let noYear = ProfileFactsDisplay(facts: HealthProfileFacts(sex: .male, dateOfBirth: DateComponents(month: 5, day: 1), menstrualCycleLengthDays: nil))
        #expect(noYear.birthYear == .missing && noYear.needsHealthDetails && !noYear.isEmpty)

        let female = ProfileFactsDisplay(
            facts: HealthProfileFacts(sex: .female, dateOfBirth: DateComponents(year: 1990, month: 5, day: 1), menstrualCycleLengthDays: 28.5)
        )
        #expect(female.sex == .value(.female) && female.birthYear == .value(1990) && female.cycle == .modeled)
        #expect(female.showsCycle && !female.needsHealthDetails)

        let male = ProfileFactsDisplay(facts: HealthProfileFacts(sex: .male, dateOfBirth: DateComponents(year: 1984), menstrualCycleLengthDays: nil))
        #expect(male.sex == .value(.male) && male.birthYear == .value(1984) && male.cycle == .notModeled)
        #expect(!male.showsCycle, "经期一行只对女性档案与未知时显示")

        // 模型经健康端口取事实；没读过才读一次。
        let health = FakeHealthAccessPort()
        let model = Self.model(FakeSettingsPort(), health: health)
        #expect(model.facts == notRead)
        await model.loadFactsIfNeeded()
        #expect(health.calls == ["reloadHealthFacts"])
        health.healthFacts = HealthProfileFacts(sex: .female, dateOfBirth: DateComponents(year: 1990), menstrualCycleLengthDays: nil)
        await model.loadFactsIfNeeded()
        #expect(health.calls == ["reloadHealthFacts"], "读过就不再自动读")
        #expect(model.facts.sex == .value(.female))
        await model.reloadFacts()
        #expect(health.calls == ["reloadHealthFacts", "reloadHealthFacts"])
    }
}
