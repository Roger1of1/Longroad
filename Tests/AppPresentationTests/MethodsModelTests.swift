import AppCore
import AppPresentation
import Experiment
import Foundation
import Testing
import VitalsCore

/// 方法页模型（阶段 6 Task 12）：章节顺序、实验一节的位置、语言只影响渲染、经端口读一次实验显示。
@Suite("方法页模型")
@MainActor
struct MethodsModelTests {

    static func sectionTopics(_ items: [MethodsModel.Item]) -> [MethodsTopic] {
        items.compactMap { item in
            if case .section(let section) = item { return section.topic }
            return nil
        }
    }

    @Test("方法页模型：章节顺序 = MethodsContent.sections，实验一节紧跟在 experimentPower 之后；缺那一节时放在最后")
    func itemOrder() throws {
        let model = MethodsModel(port: FakeExperimentStatusPort(), language: .en)
        #expect(Self.sectionTopics(model.items) == MethodsContent.sections.map(\.topic))
        #expect(model.items.count == MethodsContent.sections.count + 1)
        let experiment = try #require(model.items.firstIndex(of: .experiment))
        let power = try #require(MethodsContent.sections.firstIndex { $0.topic == .experimentPower })
        #expect(experiment == power + 1)
        #expect(model.items.filter { $0 == .experiment }.count == 1)
        #expect(Set(model.items.map(\.id)).count == model.items.count, "跳转标识不重名")

        let withoutPower = MethodsContent.sections.filter { $0.topic != .experimentPower }
        #expect(MethodsModel.items(for: withoutPower).last == .experiment)
    }

    @Test("方法页模型：语言切换只影响渲染（注入 CopyLanguage）——项与实验显示相同，标题、正文、题记、免责按注入的语言")
    func languageOnlyAffectsRendering() async throws {
        let port = FakeExperimentStatusPort()
        port.display = ExperimentDisplay(availability: .notStarted)
        let english = MethodsModel(port: port, language: .en)
        let chinese = MethodsModel(port: port, language: .zhHans)
        #expect(english.items == chinese.items)
        await english.load()
        await chinese.load()
        #expect(english.experiment == chinese.experiment)

        let section = try #require(MethodsContent.sections.first { $0.topic == .experimentPower })
        #expect(english.title(of: section) == section.title.en)
        #expect(chinese.title(of: section) == section.title.zhHans)
        #expect(english.paragraphs(of: section) == section.paragraphs.map(\.en))
        #expect(chinese.paragraphs(of: section) == section.paragraphs.map(\.zhHans))
        #expect(chinese.epigraph == "路漫漫其修远兮，吾将上下而求索")
        #expect(english.epigraph == MethodsContent.epigraph.en)
        #expect(english.epigraphSource == MethodsContent.epigraphSource.en && chinese.epigraphSource == MethodsContent.epigraphSource.zhHans)
        #expect(english.disclaimer == MethodsContent.disclaimer.en && chinese.disclaimer == MethodsContent.disclaimer.zhHans)
    }

    @Test("载入：读之前实验显示为 nil；load() 经端口读一次，原样给出")
    func loadReadsThePortOnce() async {
        let port = FakeExperimentStatusPort()
        port.display = ExperimentDisplay(availability: .running, factors: [
            ExperimentFactorDisplay(factor: .walkLength, status: .observing(n: 12, needed: 60), recentlyWeakening: false),
        ], analyzedAt: Date(timeIntervalSince1970: 1_772_294_400))
        let model = MethodsModel(port: port, language: .en)
        #expect(model.experiment == nil)
        #expect(port.calls.isEmpty)
        await model.load()
        #expect(model.experiment == port.display)
        #expect(port.calls == ["experimentStatus"])
    }
}
