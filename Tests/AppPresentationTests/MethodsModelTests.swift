import AppCore
import AppPresentation
import Experiment
import Foundation
import SceneEngine
import Testing
import VitalsCore

/// 方法页模型（阶段 6 Task 12；Field Notebook 起按首页的读数分章）：章与项的顺序、§ 编号、实验与记分卡两节的位置、语言只影响渲染、
/// 经端口读一次实验显示与记分卡。
@Suite("方法页模型")
@MainActor
struct MethodsModelTests {

    static func sectionTopics(_ items: [MethodsModel.Item]) -> [MethodsTopic] {
        items.compactMap { item in
            if case .section(let section) = item { return section.topic }
            return nil
        }
    }

    @Test("Public build (whoopAvailable false): the same page order, and no rendered paragraph names WHOOP in either language")
    func publicBuildNamesNoWhoop() {
        for language in CopyLanguage.allCases {
            let model = MethodsModel(port: FakeExperimentStatusPort(), language: language, whoopAvailable: false)
            #expect(Self.sectionTopics(model.items) == MethodsChapter.pageOrder)
            for case .section(let section) in model.items {
                for paragraph in model.paragraphs(of: section) {
                    #expect(!paragraph.localizedCaseInsensitiveContains("whoop"), "\(section.topic.rawValue): \(paragraph)")
                }
            }
        }
        let internalModel = MethodsModel(port: FakeExperimentStatusPort(), language: .en, whoopAvailable: true)
        let internalText = internalModel.items.compactMap { item -> MethodsSection? in
            if case .section(let section) = item { return section }
            return nil
        }.flatMap { internalModel.paragraphs(of: $0) }
        #expect(internalText.contains { $0.contains("WHOOP") }, "the internal build keeps the WHOOP paragraphs")
    }

    @Test("方法页模型：按首页的读数分章（画面、坡度、天气、身体年龄、今天的路、专注），章内按 MethodsChapter；记分卡紧跟 forecastModel、实验紧跟 experimentPower；§ 从 1 数起")
    func chapterOrder() throws {
        let model = MethodsModel(port: FakeExperimentStatusPort(), language: .en, whoopAvailable: true)
        #expect(model.chapters.map(\.chapter) == MethodsChapter.allCases)
        #expect(model.items == model.chapters.flatMap(\.items), "正文与目录同一份顺序")
        #expect(Self.sectionTopics(model.items) == MethodsChapter.pageOrder)
        #expect(Set(Self.sectionTopics(model.items)) == Set(MethodsContent.sections.map(\.topic)), "每个主题都在页上")
        #expect(model.items.count == MethodsContent.sections.count + 2)
        let experiment = try #require(model.items.firstIndex(of: .experiment))
        let scorecard = try #require(model.items.firstIndex(of: .forecastScorecard))
        let power = try #require(MethodsContent.sections.first { $0.topic == .experimentPower })
        let forecast = try #require(MethodsContent.sections.first { $0.topic == .forecastModel })
        #expect(model.items[experiment - 1] == .section(power))
        #expect(model.items[scorecard - 1] == .section(forecast))
        #expect(model.items.last == .experiment, "the personal experiment is the last section (§ 23; the mock's § 22)")
        #expect(Set(model.items.map(\.id)).count == model.items.count, "跳转标识不重名")

        // The mock's numbering plus one since the daily age's section (§ 2, "The figure's age each morning", 11 November 2026)
        // joined the picture chapter, as `MethodsChapterTests.numbersMatchTheMock` has it: § 10 the scorecard, § 11 how body age
        // is figured, § 23 the personal experiment (the mock's § 9, § 10 and § 22).
        let bodyAge = try #require(MethodsContent.sections.first { $0.topic == .howBodyAgeIsFigured })
        let figureAge = try #require(MethodsContent.sections.first { $0.topic == .figureAge })
        #expect(model.number(of: .section(figureAge)) == 2)
        #expect(model.number(of: .forecastScorecard) == 10)
        #expect(model.number(of: .section(bodyAge)) == 11)
        #expect(model.number(of: .experiment) == 23)
        #expect(model.chapter(of: .forecastScorecard) == .weather && model.chapter(of: .experiment) == .focus)
        #expect(model.chapter(of: .section(bodyAge)) == .bodyAge)
    }

    @Test("分章：输入里没有的主题跳过，一项也没有的章不出；记分卡与实验总在各自的章里")
    func chaptersSkipMissingTopics() {
        let onlyPower = MethodsContent.sections.filter { $0.topic == .experimentPower }
        let chapters = MethodsModel.chapters(for: onlyPower)
        #expect(chapters.map(\.chapter) == [.weather, .focus])
        #expect(chapters.first?.items == [.forecastScorecard])
        #expect(chapters.last?.items.last == .experiment)
        #expect(MethodsModel.chapters(for: []).flatMap(\.items) == [.forecastScorecard, .experiment])
    }

    @Test("方法页模型：语言切换只影响渲染（注入 CopyLanguage）——项与实验显示相同，标题、正文、题记、免责按注入的语言")
    func languageOnlyAffectsRendering() async throws {
        let port = FakeExperimentStatusPort()
        port.display = ExperimentDisplay(availability: .notStarted)
        let english = MethodsModel(port: port, language: .en, whoopAvailable: true)
        let chinese = MethodsModel(port: port, language: .zhHans, whoopAvailable: true)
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

    @Test("载入：读之前实验显示与记分卡为 nil；load() 经端口各读一次，实验原样给出、记分卡渲染成后端句子")
    func loadReadsThePortOnce() async {
        let port = FakeExperimentStatusPort()
        port.display = ExperimentDisplay(availability: .running, factors: [
            ExperimentFactorDisplay(factor: .walkLength, status: .observing(n: 12, needed: 60), recentlyWeakening: false),
        ], analyzedAt: Date(timeIntervalSince1970: 1_772_294_400))
        let model = MethodsModel(port: port, language: .en, whoopAvailable: true)
        #expect(model.experiment == nil)
        #expect(model.forecastLines == nil)
        #expect(model.scorecard == nil)
        #expect(port.calls.isEmpty)
        await model.load()
        #expect(model.experiment == port.display)
        #expect(port.calls == ["experimentStatus", "forecastScorecard"])
        #expect(model.scorecard == nil, "还没有记分卡：没有条形图")
        #expect(model.forecastLines == ForecastScorecardCopy.lines(nil, language: .en), "还没有记分卡：一句「攒够 N 条后打分」")
        #expect(model.forecastLines?.count == 1)
    }

    @Test("记分卡：有记分卡时两句（命中率与两个基线 + 结论），按注入的语言")
    func scorecardLinesFollowLanguage() async {
        let port = FakeExperimentStatusPort()
        port.scorecard = ForecastScorecard(
            evaluatedAt: Date(timeIntervalSince1970: 1_772_294_400), sceneVersion: SceneEngine.version, labels: 40,
            forecast: ForecastHitRate(hits: 26, total: 40), alwaysCloudy: ForecastHitRate(hits: 12, total: 40),
            persistence: ForecastHitRate(hits: 14, total: 40),
            versusAlwaysCloudy: .better, versusPersistence: .better, parameters: .initial
        )
        let english = MethodsModel(port: port, language: .en, whoopAvailable: true)
        let chinese = MethodsModel(port: port, language: .zhHans, whoopAvailable: true)
        await english.load()
        await chinese.load()
        #expect(english.forecastLines == ForecastScorecardCopy.lines(port.scorecard, language: .en))
        #expect(chinese.forecastLines == ForecastScorecardCopy.lines(port.scorecard, language: .zhHans))
        #expect(english.forecastLines?.count == 2)
        #expect(english.forecastLines != chinese.forecastLines)
        #expect(english.scorecard == port.scorecard && chinese.scorecard == port.scorecard, "条形图读记分卡本身，不随语言变")
    }
}
