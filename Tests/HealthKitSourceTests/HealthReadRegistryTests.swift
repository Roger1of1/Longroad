import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import HealthKitSource

/// 阶段 7 Task 4（裁定 R-P7-G1）：授权页读项表 `HealthReadItem` 是唯一来源——查询层能查的都申请过、每个新读项在授权说明的两种语言里
/// 都有一句、按档案性别申请的机制（阶段 7 Task 34 的生殖健康三类用它，裁定 R-P7-I4）。
@Suite("HealthKit 读项表")
struct HealthReadRegistryTests {

    /// 仓库根目录（本文件在 Tests/HealthKitSourceTests/ 下）。
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// 授权说明（`NSHealthShareUsageDescription`）里必须出现的词，按读项。阶段 7 之前就有的读项由原来那句概括（不逐项列词），
    /// 记在 `summarizedBeforePhase7`；之后加的读项必须在这里给两种语言的词——加一个 case 不补说明，下面第三条测试就红。
    private static let usageTerms: [HealthReadItem: (en: String, zhHans: String)] = [
        .biologicalSex: ("biological sex", "生理性别"),
        .dateOfBirth: ("date of birth", "生日"),
        .sleepAnalysis: ("sleep", "睡眠"),
        .heartRate: ("heart rate", "心率"),
        .stepCount: ("steps", "步数"),
        .workout: ("workouts", "锻炼"),
        .wheelchairUse: ("wheelchair use", "轮椅使用"),
        .walkingHeartRateAverage: ("walking heart rate", "步行心率"),
        .heartRateRecoveryOneMinute: ("heart rate recovery", "心率恢复"),
        .pushCount: ("wheelchair pushes", "轮椅推动次数"),
        // 阶段 7 车道 I Task 30：Apple 夜间来源的六项（只在夜间来源为 Apple Watch 时申请）。
        .heartRateVariabilitySDNN: ("heart rate variability", "心率变异性"),
        .respiratoryRate: ("respiratory rate", "呼吸率"),
        .oxygenSaturation: ("blood oxygen", "血氧"),
        .appleSleepingWristTemperature: ("wrist temperature", "腕温"),
        .activeEnergyBurned: ("active energy", "活动能量"),
        .physicalEffort: ("physical effort", "体能消耗"),
        // 阶段 7 Task 34：生殖健康三类（只对女性档案申请）。
        .contraceptive: ("contraception", "避孕"),
        .pregnancy: ("pregnancy", "妊娠"),
        .lactation: ("lactation", "哺乳"),
    ]
    private static let summarizedBeforePhase7: Set<HealthReadItem> = [
        .menstrualFlow, .appleStandTime, .walkingSpeed, .vo2Max, .restingHeartRate,
    ]

    private static func usageDescription() throws -> (en: String, zhHans: String) {
        let data = try Data(contentsOf: root.appendingPathComponent("App/InfoPlist.xcstrings"))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(object["strings"] as? [String: Any])
        let entry = try #require(strings["NSHealthShareUsageDescription"] as? [String: Any])
        let localizations = try #require(entry["localizations"] as? [String: Any])
        func value(_ language: String) throws -> String {
            let localization = try #require(localizations[language] as? [String: Any])
            let unit = try #require(localization["stringUnit"] as? [String: Any])
            return try #require(unit["value"] as? String)
        }
        return (try value("en"), try value("zh-Hans"))
    }

    @Test("查询层的每个量与类别都在读项表里（能查的就一定申请过；Apple 夜间来源的量在 Apple 来源下、生殖健康三类在女性档案下）；阶段 7 的三个新量与轮椅使用在表里")
    func everyQueryableTypeIsRequested() {
        let requested = HealthReadItem.requested(for: .female, nightSource: .appleWatch)
        for quantity in HealthQuantity.allCases {
            #expect(requested.contains { $0.quantity == quantity }, "\(quantity) 没有申请读权限")
        }
        for category in HealthCategory.allCases {
            #expect(requested.contains { $0.category == category }, "\(category) 没有申请读权限")
        }
        for item in [HealthReadItem.wheelchairUse, .walkingHeartRateAverage, .heartRateRecoveryOneMinute, .pushCount] {
            #expect(requested.contains(item))
        }
    }

    @Test("按档案性别申请：everyone 对谁都申请，femaleProfile 只在档案为女性时；知道性别之后只有女性档案多申请生殖健康三类")
    func audienceRule() {
        #expect(HealthReadAudience.everyone.includes(nil) && HealthReadAudience.everyone.includes(.male))
        #expect(HealthReadAudience.femaleProfile.includes(.female))
        #expect(!HealthReadAudience.femaleProfile.includes(.male), "男性档案不申请只对女性的读项")
        #expect(!HealthReadAudience.femaleProfile.includes(nil), "性别未知时不申请只对女性的读项")
        let female = HealthReadItem.allCases.filter { $0.audience == .femaleProfile }
        #expect(female == [.contraceptive, .pregnancy, .lactation], "女性专属读项只有生殖健康三类")
        let femaleCategories: [HealthCategory] = female.compactMap { $0.category }
        #expect(femaleCategories == [.contraceptive, .pregnancy, .lactation])
        // 车道 I Task 30：Apple 夜间来源的六项只在夜间来源为 Apple Watch 时申请；WHOOP 用户的授权页不变。
        let appleNight = HealthReadItem.allCases.filter { $0.audience == .appleWatchNights }
        let appleNightQuantities = appleNight.compactMap { $0.quantity }
        let allAppleNight = appleNightQuantities.allSatisfy { $0.isAppleNight }
        #expect(allAppleNight && appleNight.count == 6 && appleNightQuantities.count == 6)
        #expect(HealthReadAudience.appleWatchNights.includes(nil, nightSource: .appleWatch))
        #expect(!HealthReadAudience.appleWatchNights.includes(.female))
        let everyone = HealthReadItem.allCases.filter { $0.audience == .everyone }
        let withoutFemale = HealthReadItem.allCases.filter { $0.audience != .femaleProfile }
        for sex in [Sex?.none, .male] {
            #expect(HealthReadItem.requested(for: sex) == everyone, "男性与性别未设的档案不申请生殖健康三类")
            #expect(HealthReadItem.requested(for: sex, nightSource: .appleWatch) == withoutFemale)
            #expect(HealthReadItem.additions(for: sex).isEmpty)
        }
        #expect(HealthReadItem.requested(for: .female) == everyone + female)
        #expect(HealthReadItem.requested(for: .female, nightSource: .appleWatch) == HealthReadItem.allCases)
        #expect(HealthReadItem.additions(for: .female) == female, "女性档案二次授权只申请多出来的三项")
    }

    @Test("授权说明：阶段 7 起的每个读项在 NSHealthShareUsageDescription 的英文与简体中文里都有一句；两种语言都过 wellness 禁用表")
    func usageDescriptionCoversEveryRead() throws {
        #expect(Set(Self.usageTerms.keys).isDisjoint(with: Self.summarizedBeforePhase7))
        #expect(Set(Self.usageTerms.keys).union(Self.summarizedBeforePhase7) == Set(HealthReadItem.allCases), "新读项要在 usageTerms 里给说明词")
        let description = try Self.usageDescription()
        for (item, terms) in Self.usageTerms {
            #expect(description.en.localizedCaseInsensitiveContains(terms.en), "英文说明缺「\(terms.en)」（\(item)）")
            #expect(description.zhHans.contains(terms.zhHans), "中文说明缺「\(terms.zhHans)」（\(item)）")
        }
        #expect(CopyRules.forbiddenHits(in: description.en, language: .en, lists: [.wellness]).isEmpty)
        #expect(CopyRules.forbiddenHits(in: description.zhHans, language: .zhHans, lists: [.wellness]).isEmpty)
    }

    @Test("血压不读（AgeEngine 3.7.0，Roger 2026-11-02）：读项表里没有收缩压，授权说明的两种语言都不提血压与血压提示")
    func bloodPressureIsNotRead() throws {
        #expect(HealthReadItem(rawValue: "bloodPressureSystolic") == nil)
        let description = try Self.usageDescription()
        #expect(!description.en.localizedCaseInsensitiveContains("blood pressure"))
        #expect(!description.zhHans.contains("血压"))
    }
}
