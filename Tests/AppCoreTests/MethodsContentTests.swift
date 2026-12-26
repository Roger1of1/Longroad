import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

@Suite("方法页正文（规格 10.6「方法页与免责」、第 16 节；阶段 5 copy-en 两种语言）")
struct MethodsContentTests {

    /// 阶段 3 计划 Task 15 方法页清单的 15 个主题（规格 10.6 原文顺序）。
    private static let planTopics: [MethodsTopic] = [
        .coefficients, .shrinkage, .retentionAndOverlap, .referencePopulation, .remainingLifeExpectancy,
        .microlifeLimits, .acuteBenignCauses, .transientImmuneCost, .alcohol, .forecastModel,
        .activityRecognitionLag, .deviceMigration, .experimentPower, .nightShift, .sleepRegularityApproximation,
    ]

    @Test("Methods 含规格 10.6 的 15 个主题标题，外加数字来源、身体年龄怎么算、不确定度、未校准 VO2 四节")
    func coversEveryTopic() {
        #expect(Self.planTopics.count == 15)
        let covered = Set(MethodsContent.sections.map(\.topic))
        for topic in Self.planTopics {
            #expect(covered.contains(topic), "缺主题 \(topic.rawValue)")
        }
        for topic in [MethodsTopic.dataSources, .howBodyAgeIsFigured, .uncertainty, .vo2Calibration] {
            #expect(covered.contains(topic), "缺主题 \(topic.rawValue)")
        }
        #expect(covered == Set(MethodsTopic.allCases), "每个主题都有一节")
        #expect(MethodsContent.sections.count == MethodsTopic.allCases.count, "一个主题只写一节")
    }

    @Test("两种语言：每节有标题与正文、每段都有译文（段数逐节相同、占位符配对）；标题不重复")
    func sectionsAreNonEmpty() {
        for language in CopyLanguage.allCases {
            for section in MethodsContent.sections {
                #expect(!section.title(language).isEmpty)
                let paragraphs = section.paragraphs(language)
                #expect(!paragraphs.isEmpty && paragraphs.allSatisfy { !$0.isEmpty }, "\(section.title(language)) 没有正文")
            }
            let titles = MethodsContent.sections.map { $0.title(language) }
            #expect(Set(titles).count == titles.count)
        }
        #expect(CopyRules.translationIssues(Self.catalog).isEmpty, "\(CopyRules.translationIssues(Self.catalog))")
    }

    @Test("健康框架（裁定 R-P5-A7）：两种语言的方法页正文都不中 wellness 表；「医疗 / medical」只在免责句里")
    func wellnessFraming() {
        for entry in Self.catalog where entry.key != "methods.disclaimer" {
            for language in CopyLanguage.allCases {
                let hits = CopyRules.forbiddenHits(in: entry.copy.text(language), language: language, lists: [.wellness])
                #expect(hits.isEmpty, "\(entry.key) \(language.rawValue)：\(hits)")
                #expect(!entry.copy.text(language).contains("!"), "\(entry.key)")
            }
        }
        // 免责句必须说「非医疗器械」——它是唯一允许的例外，且只中「医疗 / medical」这一个词。
        #expect(CopyRules.forbiddenHits(in: MethodsContent.disclaimer.zhHans, language: .zhHans, lists: [.wellness]) == ["医疗"])
        #expect(CopyRules.forbiddenHits(in: MethodsContent.disclaimer.en, language: .en, lists: [.wellness]) == ["medical"])
    }

    @Test("关键事实逐字在：b 的范围、重叠项按贡献符号取端、未校准 VO2 的 ±2.6 岁、六条限制、日常原因清单、免责（中文）")
    func keyFacts() throws {
        func body(_ topic: MethodsTopic) throws -> String {
            try #require(MethodsContent.sections.first { $0.topic == topic }).paragraphs(.zhHans).joined()
        }
        #expect(try body(.coefficients).contains("b = 0.09"))
        #expect(try body(.coefficients).contains("8.5–10%"))
        #expect(try body(.retentionAndOverlap).contains("正负号各自取端点"))
        #expect(try body(.retentionAndOverlap).contains("3.2.0"))
        #expect(try body(.vo2Calibration).contains("±2.6 岁"))
        let limits = try #require(MethodsContent.sections.first { $0.topic == .microlifeLimits }).paragraphs(.zhHans)
        #expect(["一、", "二、", "三、", "四、", "五、", "六、"].allSatisfy { prefix in limits.contains { $0.hasPrefix(prefix) } })
        let benign = try body(.acuteBenignCauses)
        #expect(["饮酒", "旅行", "大强度训练", "疫苗", "月经周期", "卧室过热"].allSatisfy { benign.contains($0) })
        #expect(benign.contains("120 晚"), "ARL 按实现写出（`EngineParameters.CUSUM.targetARL0Days`），不再指向内部规格")
        #expect(try body(.forecastModel).contains("不是测量"))
        // 阶段 7 Task 26：运动分两类、慢性睡眠欠账、打卡并入、30 条启用、记分卡照直说。
        let forecast = try body(.forecastModel)
        for fact in ["60 分钟以上", "4–5 区累计 10 分钟以上", "醒着超过 16 小时", "大约一周淡去", "「感觉怎样？」", "攒够 30 条", "攒够 20 条精力回答", "照直说"] {
            #expect(forecast.contains(fact), "精神预报段缺「\(fact)」")
        }
        #expect(!forecast.contains("40 条"), "阶段 4 的 40 条已改为 30 条")
        // LP2: only the energy answer calibrates; session ratings and the feel answer do not (no "energy, else feel" fallback).
        #expect(forecast.contains("只用「感觉怎样？」里「精力呢？」那一问的回答") && !forecast.contains("没填精力就用感觉"))
        let forecastEnglish = try #require(MethodsContent.sections.first { $0.topic == .forecastModel }).paragraphs(.en).joined(separator: " ")
        #expect(forecastEnglish.contains("Only your answers to the energy question under “How do you feel?”")
            && !forecastEnglish.contains("or, without it, the feeling"))
        // R-P7-F5: the same-slot rule is per check-in, so a later check-in without energy leaves the slot without an energy answer.
        #expect(forecast.contains("同一时段只算最后一次打卡") && !forecast.contains("只算最后一次的精力"))
        #expect(forecastEnglish.contains("only the last check-in in each part of the day counts")
            && !forecastEnglish.contains("last energy answer in each part of the day"))
        #expect(forecast.contains("攒够 30 条精力回答") && forecastEnglish.contains("Once 30 energy answers have accumulated"))
        // LP1 (SceneEngine 3.8.0): a recorded nap since waking is a personal input; "only last night's sleep" is no longer true.
        #expect(forecast.contains("起床后 app 已记下的小睡") && !forecast.contains("只有昨夜的睡眠与运动时段"))
        #expect(forecastEnglish.contains("any nap the app has recorded since you woke") && !forecastEnglish.contains("only last night's sleep"))
        #expect(try body(.experimentPower).contains("关掉自评"))
        #expect(try body(.experimentPower).contains("兜底自动收尾"))
        // 阶段 4 Task 10：功效按置信序列（Task 9 的功效表）、56 天门槛、连续两周同号才定案、一年回表、用户覆盖优先。
        let experiment = try body(.experimentPower)
        for fact in ["1.0 个标准差", "0.64", "0.42", "0.7 / 0.5 / 0.3", "1.5 倍", "56 天", "连续两周", "没有新的合格读段就不算数", "一年", "设置里改过的节奏优先"] {
            #expect(experiment.contains(fact), "实验段缺「\(fact)」")
        }
        #expect(!experiment.contains("后续版本会"), "实验已在本版")
        // 阶段 7 Task 8、9（阶段 6 Task 12 对齐方法页正文）：四态原话与实验一节同一套说法；分段自评进主分析、会话结束那一次只进敏感性分析，
        // 写明选择偏倚（承接清单「实验自评结局的选择偏倚」）。
        for fact in ["四种说法", "看起来有帮助", "可能反效果", "大概没差别", "还在观察", "30 分钟内", "敏感性分析", "选择偏倚"] {
            #expect(experiment.contains(fact), "实验段缺「\(fact)」")
        }
        #expect(!experiment.contains("三种说法") && !experiment.contains("每场会话至多一条自评"), "三态与「只在会话结束时自评」是旧说法")
        #expect(try body(.sleepRegularityApproximation).contains("高估"))
        #expect(MethodsContent.disclaimer.zhHans.contains("非医疗器械"))
        #expect(MethodsContent.disclaimer.zhHans.contains("咨询医生"))
    }

    @Test("英文版与中文同一组事实：同样的数、同样的文献")
    func englishCarriesTheSameFacts() throws {
        func body(_ topic: MethodsTopic) throws -> String {
            try #require(MethodsContent.sections.first { $0.topic == topic }).paragraphs(.en).joined(separator: " ")
        }
        #expect(try body(.coefficients).contains("b = 0.09"))
        #expect(try body(.coefficients).contains("8.5–10%"))
        #expect(try body(.vo2Calibration).contains("±2.6 years"))
        #expect(try body(.acuteBenignCauses).contains("120 nights"))
        let limits = try #require(MethodsContent.sections.first { $0.topic == .microlifeLimits }).paragraphs(.en)
        #expect(["1. ", "2. ", "3. ", "4. ", "5. ", "6. "].allSatisfy { prefix in limits.contains { $0.hasPrefix(prefix) } })
        let experiment = try body(.experimentPower)
        for fact in ["1.0 standard deviation", "0.64", "0.42", "0.7 / 0.5 / 0.3", "1.5 times", "56 days", "two weeks in a row", "a full year"] {
            #expect(experiment.contains(fact), "英文实验段缺「\(fact)」")
        }
        for fact in ["four forms", "looks like it helps", "possibly the opposite", "probably no difference", "within 30 minutes", "sensitivity check", "selection bias"] {
            #expect(experiment.contains(fact), "英文实验段缺「\(fact)」")
        }
        #expect(MethodsContent.disclaimer.en.contains("Not a medical device"))
        #expect(MethodsContent.disclaimer.en.contains("doctor"))
        // 每一处数字两种语言都在：从中文段里取出的每个数（含小数），英文对应段里也出现。
        for section in MethodsContent.sections {
            for paragraph in section.paragraphs {
                for number in Self.numbers(in: paragraph.zhHans) where !Self.chineseOnlyNumbers.contains(number) {
                    #expect(paragraph.en.contains(number), "\(section.topic.rawValue)：英文缺「\(number)」")
                }
            }
        }
        // 引的文献两种语言相同。
        // van der Bles 2020 spoke for showing a range; the app shows none since D-UI-25. The fitness reference is Kaminsky 2015 since AgeEngine
        // 3.8.0; Loe 2013 is named as what it was before.
        let citations = ["Kodama 2009", "Zhang 2016", "Johansen 2013", "Windred 2024", "Studenski 2011", "Paluch 2022",
                         "Pang & Hanley 2021", "Kaminsky 2015", "Loe 2013", "Spiegelhalter 2012", "Borbély"]
        let chinese = MethodsContent.sections.flatMap { $0.paragraphs(.zhHans) }.joined()
        let english = MethodsContent.sections.flatMap { $0.paragraphs(.en) }.joined()
        for citation in citations {
            #expect(chinese.contains(citation) && english.contains(citation), "\(citation)")
        }
    }

    @Test("身体年龄怎么算（例外 E7、A10）：when there is a number, from AgeEngine's own constants, in both languages")
    func bodyAgeSectionFollowsTheEngine() throws {
        typealias Exit = AgeParameters.Display.CalibrationExit
        let section = try #require(MethodsContent.sections.first { $0.topic == .howBodyAgeIsFigured })
        #expect(section.title.en == "How body age is figured")
        let english = section.paragraphs(.en).joined(separator: " ")
        let chinese = section.paragraphs(.zhHans).joined()
        let weeks = Exit.sampleWindowDays / 7
        // The days a fitness reading counts: 28 until AgeEngine 3.7.1, 90 since 3.8.0; the mean is over `AgeInputsBuilder.vo2MaxWindowDays`.
        let hold = AgeParameters.Metric.VO2Max.bodyAgeHoldDays
        let mean = AgeInputsBuilder.vo2MaxWindowDays
        // AgeEngine 3.7.1 (D-UI-25): the first number after a week of nights and a fitness reading, "Early" until the gate opens, no
        // number without cardio fitness (its 8-week waiver is gone), walking speed only from age 50.
        for fact in [
            "It doesn't predict how long you will live", "estimates from the last \(mean) days", "the latest one from the last \(hold) days counts in full",
            "an adult's body age never goes below \(AgeParameters.Display.youngestBodyAge)", "age engine 3.8.0",
            "\(Exit.firstNumberScoredNights) scored nights", "a VO₂ max estimate from the last \(hold) days", "\"Early\"",
            "\(Exit.scoredNights) scored nights", "\(Exit.sriValidWeeks) valid weeks of sleep regularity",
            "\(Exit.vo2MaxSamples) VO₂ max estimates, at least 1 of them in the last \(weeks) weeks",
            "from age \(Int(AgeParameters.Metric.WalkingSpeed.weightAge50)) it also waits for walking speed samples in at least \(Exit.walkingSpeedWeeks) of the last \(weeks) weeks",
            "Without cardio fitness there is no number", "\(weeks) weeks after the first scored day", "on Mondays", "±10 years",
        ] {
            #expect(english.contains(fact), "英文缺「\(fact)」")
        }
        for fact in [
            "它不预测寿命", "最近 \(mean) 天 VO₂ max 估计的平均", "最近 \(hold) 天里最新的一条",
            "成年人的身体年龄不低于 \(AgeParameters.Display.youngestBodyAge) 岁", "年龄引擎 3.8.0",
            "\(Exit.firstNumberScoredNights) 个打分夜", "近 \(hold) 天里的一条 VO₂ max 估计", "「初步」",
            "满 \(Exit.scoredNights) 个打分夜", "\(Exit.sriValidWeeks) 个有效周", "\(Exit.vo2MaxSamples) 条 VO₂ max 估计（近 \(weeks) 周里至少 1 条）",
            "\(Int(AgeParameters.Metric.WalkingSpeed.weightAge50)) 岁起还要等步速近 \(weeks) 周里至少 \(Exit.walkingSpeedWeeks) 周有样本",
            "没有心肺适能就没有数字", "满 \(weeks) 周", "每周一", "±10 岁",
        ] {
            #expect(chinese.contains(fact), "中文缺「\(fact)」")
        }
        // The early estimate is marked in words only: the tally mark is gone from the UI (Roger, 20 November 2026).
        #expect(!english.contains("confidence mark") && !chinese.contains("刻痕"), "the page still describes the tally mark")
        // 每个信号值几岁：与「每个系数的文献」同一组 HR。
        for hazard in ["HR 0.87", "HR 1.12", "HR 0.88"] {
            #expect(english.contains(hazard) && chinese.contains(hazard), "缺「\(hazard)」")
        }
    }

    @Test("The formula, its factors and its references are AgeEngine 3.8.0's own, in both languages; s(age) is told of microlives only")
    func theFormulaIsTheEngines() throws {
        func body(_ topic: MethodsTopic, _ language: CopyLanguage) throws -> String {
            try #require(MethodsContent.sections.first { $0.topic == topic }).paragraphs(language).joined(separator: " ")
        }
        typealias Metric = AgeParameters.Metric
        for language in CopyLanguage.allCases {
            for topic in [MethodsTopic.dataSources, .howBodyAgeIsFigured] {
                let text = try body(topic, language)
                #expect(text.contains("Δ = Σ r·c·ln(HR) / b"), "\(topic.rawValue) \(language.rawValue)")
            }
            let everything = MethodsContent.sections.flatMap { $0.paragraphs(language) }.joined(separator: " ")
            for former in ["r·w", "w = 0", "s(age) ×", "s(年龄) ×"] where !everything.contains("17,532 × \(former)") {
                #expect(!everything.contains(former), "\(former): the formula until 3.7.1")
            }
            let coefficients = try body(.coefficients, language)
            for factor in [Metric.VO2Max.weight, Metric.SleepRHR.weight, Metric.SleepRegularity.weight] {
                #expect(coefficients.contains("c = \(factor)"))
            }
            for factor in [Metric.WalkingSpeed.weight50To64, Metric.WalkingSpeed.weightFrom65] {
                #expect(coefficients.contains("\(factor)"))
            }
            let shrinkage = try body(.shrinkage, language)
            #expect(shrinkage.contains("3.8.0") && shrinkage.contains("Pang & Hanley 2021"))
        }
        #expect(try body(.coefficients, .en).contains("our own judgment, not a measured quantity"))
        #expect(try body(.coefficients, .zhHans).contains("我们自己的判断，不是测出来的量"))

        // What a MET, 10 bpm and the ends of the sleep regularity curve move, as the engine has it.
        func years(_ metric: AgeMetric, _ value: Double) throws -> Double {
            let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
            let inputs = AgeInputs(profile: profile, metrics: [metric: MetricObservation(value: value, posteriorSD: 1)])
            let contributions = BaselineAgeCalculator.contributions(inputs, b: AgeParameters.Gompertz.b, retention: .mid)
            return try #require(contributions.first { $0.metric == metric }).years
        }
        let perMET = try years(.vo2Max, 40) - years(.vo2Max, 43.5)
        let perTenBeats = try years(.sleepRHR, 60) - years(.sleepRHR, 50)
        let most = try years(.sleepRegularity, 60)
        let least = try years(.sleepRegularity, 95)
        let effects = [
            String(format: "%.1f", perMET), String(format: "%.2f", perTenBeats), String(format: "−%.1f", -least), String(format: "+%.1f", most),
        ]
        #expect(effects == ["1.1", "0.85", "−0.5", "+2.2"])
        // The fitness references of a 40-year-old.
        let references = [Sex.male, .female].map { String(Int(AgeParameters.Norms.vo2Max(sex: $0, ageYears: 40).rounded())) }
        #expect(references == ["40", "28"])
        for language in CopyLanguage.allCases {
            for effect in effects { #expect(try body(.howBodyAgeIsFigured, language).contains(effect), "\(effect)") }
            let population = try body(.referencePopulation, language)
            #expect(population.contains("FRIEND") && !population.contains("HUNT"))
            for reference in references { #expect(population.contains(reference), "\(reference)") }
        }
    }

    @Test("The range is stored and not shown: how wide it is, as AgeEngine 3.8.0 has it, for the spec's fixture and for a typical man")
    func typicalRangeFollowsTheEngine() throws {
        let english = MethodsContent.sections.flatMap { $0.paragraphs(.en) }.joined(separator: " ")
        let chinese = MethodsContent.sections.flatMap { $0.paragraphs(.zhHans) }.joined()
        #expect(english.contains("about ±2–3 years with a VO₂ max calibration and about ±4–6 years without one"))
        #expect(chinese.contains("做过 VO₂ max 校准时约 ±2–3 岁，没做时约 ±4–6 岁"))
        #expect(!english.contains("±1–2 years") && !chinese.contains("±1–2 岁"), "the width until 3.7.1")
        // Spec 6.4's regression fixture (40-year-old man, about 1 SD better on each of the four signals): ±3.02 with a calibration, ±5.62
        // without one (`AgeIntervalPropagatorTests.typicalInputsHalfWidth`). A man of 40 at the references is at the narrow end.
        let fixture: [AgeMetric: MetricObservation] = [
            .vo2Max: MetricObservation(value: 55, posteriorSD: 2.0),
            .sleepRHR: MetricObservation(value: 52, posteriorSD: 1.5),
            .sleepRegularity: MetricObservation(value: 88, posteriorSD: 3.0),
            .walkingSpeed: MetricObservation(value: 1.4, posteriorSD: 0.05),
        ]
        let typical: [AgeMetric: MetricObservation] = [
            .vo2Max: MetricObservation(value: 36, posteriorSD: 1.2),
            .sleepRHR: MetricObservation(value: 56, posteriorSD: 1.0),
            .sleepRegularity: MetricObservation(value: 80, posteriorSD: 3.0),
            .walkingSpeed: MetricObservation(value: 1.3, posteriorSD: 0.05),
        ]
        let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        for metrics in [fixture, typical] {
            let calibrated = AgeIntervalPropagator.interval(AgeInputs(profile: profile, metrics: metrics, vo2MaxCalibrationOffset: 0))
            let uncalibrated = AgeIntervalPropagator.interval(AgeInputs(profile: profile, metrics: metrics))
            #expect((2...3).contains(Int(calibrated.halfWidth.rounded())), "\(calibrated.halfWidth)")
            #expect((4...6).contains(Int(uncalibrated.halfWidth.rounded())), "\(uncalibrated.halfWidth)")
        }
    }

    /// The scene Home and the Home Screen widgets draw nothing ahead of the person (`SceneParameters.withoutProjectedPosition`); the page
    /// "Steps" keeps the dashed line, in its chart.
    @Test("D-UI-25: where today's pace leads is told of the Steps page, not of dashes ahead of the person")
    func theWayAheadIsOnTheStepsPage() throws {
        let picture = try #require(MethodsContent.sections.first { $0.topic == .readingTheScene })
        let english = picture.paragraphs(.en).joined(separator: " ")
        let chinese = picture.paragraphs(.zhHans).joined()
        #expect(!english.localizedCaseInsensitiveContains("dashes ahead") && !chinese.contains("前方"))
        #expect(english.contains("The dashed line on the Steps page") && chinese.contains("「步数」页上的虚线"))
    }

    @Test("D-UI-25: body age is not hidden, its range is not on the page, and the person is not faded: Methods no longer says so")
    func nothingOfTheOldDisplay() {
        let english = MethodsContent.sections.flatMap { $0.paragraphs(.en) }.joined(separator: " ")
        let chinese = MethodsContent.sections.flatMap { $0.paragraphs(.zhHans) }.joined()
        for stale in ["hidden until you choose", "likely range", "faded", "opacity", "±0 yrs", "middle build"] {
            #expect(!english.localizedCaseInsensitiveContains(stale), "\(stale)")
        }
        for stale in ["默认遮住", "可能区间", "略虚", "不透明度", "±0 岁", "中等体型"] {
            #expect(!chinese.contains(stale), "\(stale)")
        }
        // Beside numbers the noun reads as "number": the paragraphs on body age say "you" or "the person" (the plan, 3.6).
        let topics: [MethodsTopic] = [.howBodyAgeIsFigured, .coefficients, .retentionAndOverlap, .referencePopulation, .uncertainty, .vo2Calibration, .shrinkage]
        for section in MethodsContent.sections where topics.contains(section.topic) {
            for paragraph in section.paragraphs(.en) {
                #expect(!paragraph.localizedCaseInsensitiveContains("the figure"), "\(section.topic.rawValue)")
            }
        }
    }

    @Test("血压不进身体年龄（AgeEngine 3.7.0，Roger 2026-11-02）：方法页两种语言都不提血压、血压计、血压提示与 Lewington 2002；身体年龄是四个信号")
    func bodyAgeUsesNoBloodPressure() throws {
        #expect(AgeMetric.allCases.count == 4)
        for section in MethodsContent.sections {
            for paragraph in section.paragraphs {
                for term in ["blood pressure", "cuff", "Lewington", "mmHg", "hypertension"] {
                    #expect(!paragraph.en.localizedCaseInsensitiveContains(term), "\(section.topic.rawValue)：英文提到「\(term)」")
                }
                for term in ["血压", "Lewington", "mmHg"] {
                    #expect(!paragraph.zhHans.contains(term), "\(section.topic.rawValue)：中文提到「\(term)」")
                }
            }
        }
        let section = try #require(MethodsContent.sections.first { $0.topic == .howBodyAgeIsFigured })
        #expect(section.paragraphs(.en).joined(separator: " ").contains("Four slow signals"))
        #expect(section.paragraphs(.zhHans).joined().contains("四个变化慢的信号"))
    }

    @Test("睡眠规律性按 AgeEngine 3.4.0 的五分位节点写（裁定 R-P7-8），不再是「每 +10 分 HR 0.87」；参照是队列中位 81")
    func sleepRegularityFollowsTheCurve() throws {
        let english = try #require(MethodsContent.sections.first { $0.topic == .coefficients }).paragraphs(.en).joined(separator: " ")
        let chinese = try #require(MethodsContent.sections.first { $0.topic == .coefficients }).paragraphs(.zhHans).joined()
        let knots = AgeParameters.Metric.SleepRegularity.knots
        for knot in knots {
            let point = String(format: "%.1f", knot.sri)
            #expect(english.contains(point) && chinese.contains(point), "缺节点 SRI \(point)")
        }
        for knot in knots.dropFirst() {
            let hazard = String(format: "%.2f", knot.hazardRatio)
            #expect(english.contains(hazard) && chinese.contains(hazard), "缺节点 HR \(hazard)")
        }
        #expect(!english.contains("each +10 points carries HR 0.87") && !chinese.contains("每 +10 分 HR 0.87"), "3.3.0 的线性说法已过时")
        let reference = String(Int(AgeParameters.Metric.SleepRegularity.reference))
        let population = try #require(MethodsContent.sections.first { $0.topic == .referencePopulation })
        #expect(population.paragraphs(.en).joined().contains("SRI to \(reference)"))
        #expect(population.paragraphs(.zhHans).joined().contains("SRI 参照 \(reference)"))
    }

    @Test("D-UI-25: the page opens with what Home, its answers and Details say (the hill is your recovery, the sky your energy, the person you), and with the engines' own numbers")
    func opensInHomesWords() throws {
        func body(_ topic: MethodsTopic, _ language: CopyLanguage) throws -> String {
            try #require(MethodsContent.sections.first { $0.topic == topic }).paragraphs(language).joined(separator: " ")
        }
        let english = try body(.readingTheScene, .en)
        let chinese = try body(.readingTheScene, .zhHans)
        for fact in ["The hill is your recovery", "The sky is your energy", "The person is you"] { #expect(english.contains(fact), "\(fact)") }
        for fact in ["坡是你的恢复", "天空是你接下来一到三小时的精力", "小人就是你"] { #expect(chinese.contains(fact), "\(fact)") }
        // What the hill compares, what a short night moves, how long an answer holds.
        let nights = EngineParameters.SWC.rollingWindowCycles
        let shortNight = Int(AgeParameters.Microlife.Sleep.shortThreshold / 3_600)
        #expect(english.contains("your last \(nights) nights with what's normal for you") && chinese.contains("最近 \(nights) 晚和你自己的平常比"))
        #expect(english.contains("a night under \(shortNight) hours") && chinese.contains("睡不到 \(shortNight) 小时"))
        #expect(SceneConstants.Scene.CurrentEnergy.validity == 3 * 3_600)
        #expect(english.contains("for up to three hours") && chinese.contains("最多管三小时"))
        // One bad night does not make a steep hill: the page must not say it does, and says that a change is a lasting one.
        #expect(english.contains("It only changes after a clear, lasting shift") && chinese.contains("只有明显而持续的变化才会改"))

        // The names the screens no longer use (the plan, 2.4).
        for section in MethodsContent.sections {
            let english = ([section.title(.en)] + section.paragraphs(.en)).joined(separator: " ")
            let chinese = ([section.title(.zhHans)] + section.paragraphs(.zhHans)).joined()
            for former in ["the figure", "hillside", "resistance", "status", "caption line", "one-tap", "readout for each"] {
                #expect(!english.localizedCaseInsensitiveContains(former), "\(section.topic.rawValue): \(former)")
            }
            for former in ["山坡", "阻力", "状态四档", "状态档", "字幕行", "一键打卡", "精神头"] {
                #expect(!chinese.contains(former), "\(section.topic.rawValue)：\(former)")
            }
        }
    }

    @Test("A1、A4、D-UI-8：正文不再讲点小人看年龄、单击开始、「只有一个画面」与「校准中只显示 Calibrating」")
    func noRemovedGestures() {
        for section in MethodsContent.sections {
            let english = section.paragraphs(.en).joined(separator: " ")
            let chinese = section.paragraphs(.zhHans).joined()
            for stale in ["tap the figure", "tapping the figure", "single screen", "only shows \"Calibrating\""] {
                #expect(!english.contains(stale), "\(section.topic.rawValue)：英文还在讲「\(stale)」")
            }
            for stale in ["点小人", "只有一个画面", "只显示「校准中」"] {
                #expect(!chinese.contains(stale), "\(section.topic.rawValue)：中文还在讲「\(stale)」")
            }
        }
    }

    @Test("题记（裁定 R-P6-33）：两种语言都在——中文原句、英文意译与出处；不带数字（进 catalog，同样过禁用词与译文配对）")
    func epigraphInBothLanguages() {
        #expect(MethodsContent.epigraph.zhHans == "路漫漫其修远兮，吾将上下而求索")
        #expect(MethodsContent.epigraph.en == "The road ahead is long and winding; I will keep searching, high and low.")
        #expect(MethodsContent.epigraphSource.zhHans.contains("屈原") && MethodsContent.epigraphSource.zhHans.contains("《离骚》"))
        #expect(MethodsContent.epigraphSource.en.contains("Qu Yuan") && MethodsContent.epigraphSource.en.contains("Li Sao"))
        for copy in [MethodsContent.epigraph, MethodsContent.epigraphSource] {
            for language in CopyLanguage.allCases {
                #expect(!copy.text(language).isEmpty)
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(copy.text(language)), "\(copy.text(language))")
            }
        }
        #expect(Self.catalog.contains { $0.key == "methods.epigraph" } && Self.catalog.contains { $0.key == "methods.epigraphSource" })
    }

    // MARK: - Public build (docs/plans/2026-10-22-public-release-apple-watch-only.md)

    @Test("Public build: same topics, order and titles; no paragraph names WHOOP in either language; the build switch picks the variant")
    func publicSectionsNameNoWhoop() {
        let publicSections = MethodsContent.publicSections
        #expect(publicSections.map(\.topic) == MethodsContent.sections.map(\.topic))
        #expect(publicSections.map(\.title) == MethodsContent.sections.map(\.title))
        for section in publicSections {
            for language in CopyLanguage.allCases {
                let paragraphs = section.paragraphs(language)
                #expect(!paragraphs.isEmpty, "\(section.topic.rawValue) has no paragraph left")
                for paragraph in paragraphs {
                    #expect(!paragraph.localizedCaseInsensitiveContains("whoop"), "\(section.topic.rawValue) \(language.rawValue): \(paragraph)")
                }
            }
        }
        #expect(MethodsContent.buildSections(whoopAvailable: true) == MethodsContent.sections)
        #expect(MethodsContent.buildSections(whoopAvailable: false) == publicSections)
        let internalNamesWhoop = MethodsContent.sections.flatMap { $0.paragraphs(.en) }.contains { $0.contains("WHOOP") }
        #expect(internalNamesWhoop, "the internal build keeps its WHOOP paragraphs")
    }

    @Test("Public build: every replacement still matches a paragraph of the internal text, and every WHOOP paragraph has one")
    func publicReplacementsTrackTheInternalText() {
        let internalParagraphs = Set(MethodsContent.sections.flatMap(\.paragraphs).map(\.en))
        for key in MethodsContent.publicReplacements.keys {
            #expect(internalParagraphs.contains(key), "stale replacement key: \(key.prefix(60))")
        }
        for paragraph in MethodsContent.sections.flatMap(\.paragraphs) where paragraph.en.contains("WHOOP") || paragraph.zhHans.contains("WHOOP") {
            #expect(MethodsContent.publicReplacements.keys.contains(paragraph.en), "no public wording for: \(paragraph.en.prefix(60))")
        }
    }

    @Test("Public build: the rewritten paragraphs pass the same copy rules (translation pairs, wellness framing, numbers in both languages)")
    func publicReplacementsFollowTheCopyRules() {
        let replacements: [LocalizedCopy] = MethodsContent.publicReplacements.values.compactMap { $0 }
        let entries: [CopyEntry] = replacements.enumerated().map { CopyEntry("methods.public.\($0.offset)", $0.element) }
        #expect(CopyRules.translationIssues(entries).isEmpty, "\(CopyRules.translationIssues(entries))")
        for copy in replacements {
            for language in CopyLanguage.allCases {
                #expect(CopyRules.forbiddenHits(in: copy.text(language), language: language, lists: [.wellness]).isEmpty, "\(copy.en)")
            }
            for number in Self.numbers(in: copy.zhHans) where !Self.chineseOnlyNumbers.contains(number) {
                #expect(copy.en.contains(number), "English lacks \(number): \(copy.en.prefix(60))")
            }
        }
    }

    // MARK: - 夹具

    /// 方法页全部句子（标题、正文、免责）。
    static var catalog: [CopyEntry] {
        MethodsContent.sections.flatMap { section in
            [CopyEntry("methods.\(section.topic.rawValue).title", section.title)]
                + section.paragraphs.enumerated().map { CopyEntry("methods.\(section.topic.rawValue).\($0.offset)", $0.element) }
        } + [
            CopyEntry("methods.epigraph", MethodsContent.epigraph),
            CopyEntry("methods.epigraphSource", MethodsContent.epigraphSource),
            CopyEntry("methods.disclaimer", MethodsContent.disclaimer),
        ]
    }

    /// 中文里用阿拉伯数字、英文里按英语习惯写成词或序号的数（「第 3–4 夜」→「third or fourth night」、「连续两次」等不含数字）。
    static let chineseOnlyNumbers: Set<String> = ["3", "4"]

    /// 段落里的数（连续的数字与小数点，去掉末尾的点）。
    static func numbers(in text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            if character.isASCII, character.isNumber || (character == "." && !current.isEmpty) {
                current.append(character)
            } else if !current.isEmpty {
                result.append(current.hasSuffix(".") ? String(current.dropLast()) : current)
                current = ""
            }
        }
        if !current.isEmpty { result.append(current.hasSuffix(".") ? String(current.dropLast()) : current) }
        return result
    }
}
