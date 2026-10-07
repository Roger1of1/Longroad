import AppCore
import Foundation
import Observation
import VitalsCore

/// 方法页（`MethodsScreen`）的模型（阶段 6 Task 12，规格 10.6「方法页与免责」、9.3；裁定 R-P6-13）。
///
/// - 项（`items`）：`MethodsContent.sections` 的原顺序，个人实验一节（`.experiment`）紧跟在 `experimentPower`（「个人实验能看出多少」）
///   之后、预报记分卡（`.forecastScorecard`）紧跟在 `forecastModel`（「精神预报怎么来」）之后——先讲方法，再给本人的结果。
///   目录（页首的跳转列表）与正文共用这一份顺序。
/// - 正文是后端句子（`MethodsContent`，两种语言），由模型按注入的 `CopyLanguage` 渲染（裁定 R-P6-2：模型不出视图字，视图字走目录）；
///   语言只影响渲染，项与实验显示不随语言变。
/// - 实验显示与记分卡经 `ExperimentStatusPort` 读（`load()`）；读之前为 nil（视图显示进度）。记分卡渲染成后端句子
///   （`ForecastScorecardCopy.lines`：命中率与两个基线并列 + 一句结论；不够 20 条标签时一句「攒够 N 条后打分」）。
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

    @ObservationIgnored private let port: any ExperimentStatusPort
    /// 后端句子的语言（app 传 `AppLanguage.current`）。
    public let language: CopyLanguage
    public let items: [Item]
    /// 个人实验的显示；nil = 还没读。
    public private(set) var experiment: ExperimentDisplay?
    /// 预报记分卡的句子（后端句子，按注入的语言）；nil = 还没读。
    public private(set) var forecastLines: [String]?

    public init(port: any ExperimentStatusPort, language: CopyLanguage) {
        self.port = port
        self.language = language
        // 初始化完成之前不碰 `Self`（类的 `Self` 要经 `self` 取动态类型）。
        items = MethodsModel.items(for: MethodsContent.sections)
    }

    /// 正文各节的顺序，实验一节插在 `experimentPower` 之后、记分卡插在 `forecastModel` 之后；没有对应那一节时放在最后
    ///（纯函数，`MethodsContent` 以外的输入只给测试用）。
    public static func items(for sections: [MethodsSection]) -> [Item] {
        var items: [Item] = []
        for section in sections {
            items.append(.section(section))
            if section.topic == .experimentPower { items.append(.experiment) }
            if section.topic == .forecastModel { items.append(.forecastScorecard) }
        }
        if !items.contains(.experiment) { items.append(.experiment) }
        if !items.contains(.forecastScorecard) { items.append(.forecastScorecard) }
        return items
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
        forecastLines = ForecastScorecardCopy.lines(await port.forecastScorecard(), language: language)
    }
}
