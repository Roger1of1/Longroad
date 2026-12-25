import AppCore

/// 方法页按首页的读数分章（Field Notebook 样稿 unlock-settings-methods 的 `p-meth`：「Contents are filed under the Home entries」）：
/// 「画面」一章在前，然后恢复、精力、身体年龄、步数、专注（since 25 December 2026, D-UI-25, the readings' own names; the cases keep
/// theirs: `slope`, `weather`, `todaysRoad`）。每章列它下面的几节——`MethodsContent` 的主题，加上本人的两样结果：
/// 预报记分卡在精力一章（紧跟「精力预报是人群模型」），个人实验在专注一章（紧跟「个人实验能看出多少」）。§ 编号按这个顺序从 1 数起
///（`MethodsModel`）。
///
/// 只 import AppCore（主题枚举），与 `MethodsContent` 的几个文件一起在云端探测包里编、跑测试。新加 `MethodsTopic` 时 `chapter(of:)`
/// 的 `switch` 逼着归章，`pageOrder` 漏写由测试抓（`MethodsChapterTests`）。
public enum MethodsChapter: String, Sendable, Equatable, CaseIterable, Identifiable {
    /// 画面怎么读、数字从哪来、换机（首页那幅画本身）。
    case picture
    case slope
    case weather
    case bodyAge
    case todaysRoad
    case focus

    public var id: String { rawValue }

    /// 一章里的一项：一节正文（主题），或本人的两样结果之一。
    public enum Entry: Sendable, Equatable {
        case topic(MethodsTopic)
        case forecastScorecard
        case experiment
    }

    /// 全部主题在页上的顺序（章内按讲解的先后：先讲方法、再讲边界）。每个主题恰好一次。
    public static let pageOrder: [MethodsTopic] = [
        .readingTheScene, .figureAge, .dataSources, .deviceMigration,
        .acuteBenignCauses, .transientImmuneCost, .alcohol, .nightShift,
        .forecastModel,
        .howBodyAgeIsFigured, .coefficients, .retentionAndOverlap, .referencePopulation, .uncertainty, .vo2Calibration,
        .sleepRegularityApproximation,
        .shrinkage, .remainingLifeExpectancy, .microlifeLimits, .activityRecognitionLag,
        .experimentPower,
    ]

    /// 主题归哪一章。
    public static func chapter(of topic: MethodsTopic) -> MethodsChapter {
        switch topic {
        case .readingTheScene, .figureAge, .dataSources, .deviceMigration:
            .picture
        case .acuteBenignCauses, .transientImmuneCost, .alcohol, .nightShift:
            .slope
        case .forecastModel:
            .weather
        case .howBodyAgeIsFigured, .coefficients, .retentionAndOverlap, .referencePopulation, .uncertainty, .vo2Calibration,
             .sleepRegularityApproximation:
            .bodyAge
        // s(age) multiplies microlives only, since AgeEngine 3.8.0: it stands beside the remaining life expectancy they divide by.
        case .shrinkage, .remainingLifeExpectancy, .microlifeLimits, .activityRecognitionLag:
            .todaysRoad
        case .experimentPower:
            .focus
        }
    }

    /// 这一章在页上的各项：本章的主题按 `pageOrder`，记分卡接在精力一章末尾、个人实验接在专注一章末尾。
    public var entries: [Entry] {
        let topics: [Entry] = Self.pageOrder.filter { Self.chapter(of: $0) == self }.map { Entry.topic($0) }
        switch self {
        case .weather: return topics + [.forecastScorecard]
        case .focus: return topics + [.experiment]
        case .picture, .slope, .bodyAge, .todaysRoad: return topics
        }
    }
}
