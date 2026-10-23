import AppCore
import Foundation
import Observation
import SceneEngine
import VitalsCore

/// 方法页（`MethodsScreen`）的模型（阶段 6 Task 12，规格 10.6「方法页与免责」、9.3；裁定 R-P6-13；Field Notebook 样稿 `p-meth`）。
///
/// - 章与项（`chapters`、`items`）：按首页的读数分章（`MethodsChapter`：画面、坡度、天气、身体年龄、今天的路、专注），章内是
///   `MethodsContent` 的各节，预报记分卡（`.forecastScorecard`）接在「精神预报是人群模型」之后、个人实验（`.experiment`）接在
///   「个人实验能看出多少」之后——先讲方法，再给本人的结果。目录与正文共用这一份顺序，§ 编号从 1 数起（`number(of:)`）。
/// - 正文是后端句子（`MethodsContent`，两种语言），由模型按注入的 `CopyLanguage` 渲染（裁定 R-P6-2：模型不出视图字，视图字走目录）；
///   语言只影响渲染，章、项与实验显示不随语言变。
/// - 实验显示与记分卡经 `ExperimentStatusPort` 读（`load()`）；读之前为 nil。记分卡另渲染成后端句子（`ForecastScorecardCopy.lines`：
///   命中率与两个基线并列 + 一句结论；不够 20 条标签时一句「攒够 N 条后打分」），条形图读 `scorecard` 的三个命中率（D-UI-10 第 10 条）。
@Observable @MainActor
public final class MethodsModel {

    /// 方法页上的一项：一节正文、个人实验一节，或预报记分卡一节。
    public enum Item: Sendable, Equatable, Identifiable {
        case section(MethodsSection)
        case experiment
        case forecastScorecard

        /// 跳转与列表的标识：正文按主题（`MethodsTopic.rawValue`），实验与记分卡两节固定为 `"experiment"`、`"forecastScorecard"`
        ///（不与任何主题重名）。
        public var id: String {
            switch self {
            case .section(let section): section.topic.rawValue
            case .experiment: "experiment"
            case .forecastScorecard: "forecastScorecard"
            }
        }
    }

    /// 方法页上的一章：首页的一个读数（或「画面」本身）与它下面的各项，按页上的顺序。
    public struct Chapter: Sendable, Equatable, Identifiable {
        public let chapter: MethodsChapter
        public let items: [Item]

        public var id: String { chapter.rawValue }

        public init(chapter: MethodsChapter, items: [Item]) {
            self.chapter = chapter
            self.items = items
        }
    }

    @ObservationIgnored private let port: any ExperimentStatusPort
    /// 后端句子的语言（app 传 `AppLanguage.current`）。
    public let language: CopyLanguage
    /// 各章（目录按它分组）。
    public let chapters: [Chapter]
    /// 全部项，按页上的顺序（= 各章的项接起来）。
    public let items: [Item]
    /// 个人实验的显示；nil = 还没读。
    public private(set) var experiment: ExperimentDisplay?
    /// 预报记分卡的句子（后端句子，按注入的语言）；nil = 还没读。
    public private(set) var forecastLines: [String]?
    /// 预报记分卡本身（条形图的三个命中率与评分时刻）；还没读或还没有记分卡（可评分的标签不够）为 nil。
    public private(set) var scorecard: ForecastScorecard?

    /// `whoopAvailable`: the build variant (public release scope). False = the public build's text, which names no WHOOP
    /// (`MethodsContent.publicSections`).
    public init(port: any ExperimentStatusPort, language: CopyLanguage, whoopAvailable: Bool) {
        self.port = port
        self.language = language
        // 初始化完成之前不碰 `Self`（类的 `Self` 要经 `self` 取动态类型）。
        let chapters = MethodsModel.chapters(for: MethodsContent.buildSections(whoopAvailable: whoopAvailable))
        self.chapters = chapters
        items = chapters.flatMap(\.items)
    }

    /// 各章与它的项（纯函数，`MethodsContent` 以外的输入只给测试用）：章按 `MethodsChapter.allCases`，章内按 `MethodsChapter.entries`；
    /// 输入里没有的主题跳过，一项也没有的章不出。
    public static func chapters(for sections: [MethodsSection]) -> [Chapter] {
        MethodsChapter.allCases.compactMap { chapter -> Chapter? in
            let items: [Item] = chapter.entries.compactMap { entry -> Item? in item(for: entry, in: sections) }
            return items.isEmpty ? nil : Chapter(chapter: chapter, items: items)
        }
    }

    /// 章里的一项对应的页上项；主题不在输入里为 nil。
    private static func item(for entry: MethodsChapter.Entry, in sections: [MethodsSection]) -> Item? {
        switch entry {
        case .topic(let topic):
            guard let section = sections.first(where: { $0.topic == topic }) else { return nil }
            return .section(section)
        case .forecastScorecard:
            return .forecastScorecard
        case .experiment:
            return .experiment
        }
    }

    /// 一项的 § 编号（页上从 1 数起）；不在页上为 nil。
    public func number(of item: Item) -> Int? {
        items.firstIndex(of: item).map { $0 + 1 }
    }

    /// 一项所在的章；不在页上为 nil。
    public func chapter(of item: Item) -> MethodsChapter? {
        chapters.first { $0.items.contains(item) }?.chapter
    }

    // MARK: - 渲染（按注入的语言）

    /// 页头题记（裁定 R-P6-33）与出处。
    public var epigraph: String { MethodsContent.epigraph.text(language) }
    public var epigraphSource: String { MethodsContent.epigraphSource.text(language) }
    /// 底部免责（规格 10.6：首启页与方法页底部各一次）。
    public var disclaimer: String { MethodsContent.disclaimer.text(language) }

    public func title(of section: MethodsSection) -> String {
        section.title(language)
    }

    public func paragraphs(of section: MethodsSection) -> [String] {
        section.paragraphs(language)
    }

    // MARK: - 载入

    /// 读一次实验显示与记分卡（进页时；`.task`）。
    public func load() async {
        experiment = await port.experimentStatus()
        let card: ForecastScorecard? = await port.forecastScorecard()
        scorecard = card
        forecastLines = ForecastScorecardCopy.lines(card, language: language)
    }
}
