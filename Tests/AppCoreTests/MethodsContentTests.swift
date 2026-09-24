import Foundation
import Testing
@testable import AppCore

@Suite("方法页正文（规格 10.6「方法页与免责」、第 16 节）")
struct MethodsContentTests {

    /// 阶段 3 计划 Task 15 方法页清单的 15 个主题（规格 10.6 原文顺序）。
    private static let planTopics: [MethodsTopic] = [
        .coefficients, .shrinkage, .retentionAndOverlap, .referencePopulation, .remainingLifeExpectancy,
        .microlifeLimits, .acuteBenignCauses, .transientImmuneCost, .alcohol, .forecastModel,
        .activityRecognitionLag, .deviceMigration, .experimentPower, .nightShift, .sleepRegularityApproximation,
    ]

    @Test("Methods 含规格 10.6 的 15 个主题标题，外加数字来源、不确定度、未校准 VO2 三节")
    func coversEveryTopic() {
        #expect(Self.planTopics.count == 15)
        let covered = Set(MethodsContent.sections.map(\.topic))
        for topic in Self.planTopics {
            #expect(covered.contains(topic), "缺主题 \(topic.rawValue)")
        }
        for topic in [MethodsTopic.dataSources, .uncertainty, .vo2Calibration] {
            #expect(covered.contains(topic), "缺主题 \(topic.rawValue)")
        }
        #expect(covered == Set(MethodsTopic.allCases), "每个主题都有一节")
        #expect(MethodsContent.sections.count == MethodsTopic.allCases.count, "一个主题只写一节")
    }

    @Test("每节有标题与正文；标题不重复")
    func sectionsAreNonEmpty() {
        for section in MethodsContent.sections {
            #expect(!section.title.isEmpty)
            #expect(!section.paragraphs.isEmpty && section.paragraphs.allSatisfy { !$0.isEmpty }, "\(section.title) 没有正文")
        }
        let titles = MethodsContent.sections.map(\.title)
        #expect(Set(titles).count == titles.count)
    }

    @Test("关键事实逐字在：b 的范围、重叠项按贡献符号取端、未校准 VO2 的 ±2.6 岁、六条限制、良性原因清单、免责")
    func keyFacts() throws {
        func body(_ topic: MethodsTopic) throws -> String {
            try #require(MethodsContent.sections.first { $0.topic == topic }).paragraphs.joined()
        }
        #expect(try body(.coefficients).contains("b = 0.09"))
        #expect(try body(.coefficients).contains("8.5–10%"))
        #expect(try body(.retentionAndOverlap).contains("正负号各自取端点"))
        #expect(try body(.retentionAndOverlap).contains("3.2.0"))
        #expect(try body(.vo2Calibration).contains("±2.6 岁"))
        let limits = try #require(MethodsContent.sections.first { $0.topic == .microlifeLimits }).paragraphs
        #expect(["一、", "二、", "三、", "四、", "五、", "六、"].allSatisfy { prefix in limits.contains { $0.hasPrefix(prefix) } })
        let benign = try body(.acuteBenignCauses)
        #expect(["饮酒", "旅行", "大强度训练", "疫苗", "月经周期", "卧室过热"].allSatisfy { benign.contains($0) })
        #expect(try body(.forecastModel).contains("不是测量"))
        #expect(try body(.experimentPower).contains("关掉自评"))
        #expect(try body(.experimentPower).contains("兜底自动收尾"))
        // 阶段 4 Task 10：功效按置信序列（Task 9 的功效表）、56 天门槛、连续两周同号才定案、一年回表、用户覆盖优先。
        let experiment = try body(.experimentPower)
        for fact in ["1.0 个标准差", "0.64", "0.42", "0.7 / 0.5 / 0.3", "1.5 倍", "56 天", "连续两周", "没有新的合格读段就不算数", "一年", "设置里改过的节奏优先"] {
            #expect(experiment.contains(fact), "实验段缺「\(fact)」")
        }
        #expect(!experiment.contains("后续版本会"), "实验已在本版")
        #expect(try body(.sleepRegularityApproximation).contains("高估"))
        #expect(MethodsContent.disclaimer.contains("非医疗器械"))
        #expect(MethodsContent.disclaimer.contains("咨询医生"))
    }
}
