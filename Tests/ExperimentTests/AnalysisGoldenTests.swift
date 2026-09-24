import Foundation
import Testing
import VitalsCore
@testable import Experiment

/// 金标准：整条分析链（合格判定 → 建行：处理列中心化、carry、ȳprev、坡度编码、休息日 → 零方差丢列 → OLS → 按日聚合 Newey–West
/// 滞后 7 → n/(n−q) 校正 → 置信序列 m(n) 与固定 n 区间 → 远端按周期聚合暴露）与 Python 独立实现对拍。
///
/// **生成方式**：`python3 tools/experiment_analysis_reference.py`（numpy 2.4.2 / Python 3.14），数据集是脚本里的 `GOLDEN`、
/// `NEXT_DEVIATION`、`MORNING_DEVIATION`，与下面的 `table`、`nextDeviation`、`morningDeviation` 逐行相同；期望值是脚本
/// 「rating / heartRate / distal」三段输出原样抄录，**不是**从 Swift 输出反推。脚本刻意用不同写法（LU 求逆、补零完整日序列上的
/// 教科书式 Ω、carry 取上一单元的处理列值、CS 乘数用 Waudby-Smith 等论文里均值半宽的原式），所以按相对 1e-9 对拍而不是逐位。
@Suite("实验分析金标准（与 Python 独立实现对拍）")
struct AnalysisGoldenTests {
    typealias Fixture = AnalysisFixture
    static let h = 0.5

    /// (日, 会话, k, pW, W, pI, I, tier, rest, rating, hr, hrCoverage, 排除原因) —— 与 Python `GOLDEN` 逐行相同。
    static let table: [AnalysisFixture.Row] = [
        Fixture.row(0, 1, 0, nil, nil, h, 1, .steady, false, 3, 4.2, 0.9),
        Fixture.row(0, 1, 1, h, 1, h, 0, .steady, false, 4, 6.1, 0.8),
        Fixture.row(0, 1, 2, h, 0, h, 1, .steady, false, 3, 2.5, 1.0),
        Fixture.row(0, 1, 3, h, 1, h, 1, .steady, false, 5, 7.7, 0.7),
        Fixture.row(1, 2, 0, nil, nil, h, 0, .go, false, 4, 3.3, 0.95),
        Fixture.row(1, 2, 1, h, 0, h, 0, .go, false, 2, 1.9, 0.5),
        Fixture.row(1, 2, 2, h, 1, h, 1, .go, false, 4, 5.4, 0.85),
        Fixture.row(2, 3, 0, nil, nil, h, 1, .care, true, 2, 8.0, 0.9),
        Fixture.row(2, 3, 1, h, 1, h, 0, .care, true, 3, 6.6, 0.9),
        Fixture.row(2, 3, 2, h, 0, h, 0, .care, true, 2, 3.1, 0.6),
        Fixture.row(4, 4, 0, nil, nil, h, 0, .steady, false, 3, 2.2, 0.9),
        Fixture.row(4, 4, 1, 1.0, 1, h, 1, .steady, false, 4, 5.0, 0.9),
        Fixture.row(4, 4, 2, 1.0, 1, h, 0, .steady, false, 4, 4.4, 0.9),
        Fixture.row(4, 4, 3, 1.0, 1, h, 1, .steady, false, 5, 6.8, 0.9),
        Fixture.row(5, 5, 0, nil, nil, h, 0, nil, nil, 3, nil, nil),
        Fixture.row(5, 5, 1, h, 0, h, 1, nil, nil, 2, 3.9, 0.75),
        Fixture.row(5, 5, 2, h, 1, h, 0, nil, nil, 4, 5.5, 0.7),
        Fixture.row(5, 6, 0, nil, nil, h, 1, nil, nil, 3, 4.0, 0.9),
        Fixture.row(5, 6, 1, h, 1, h, 1, nil, nil, 5, 7.1, 0.9),
        Fixture.row(7, 7, 0, nil, nil, nil, nil, .recover, true, 2, 1.0, 0.9),
        Fixture.row(7, 7, 1, nil, nil, nil, nil, .recover, true, 1, 0.5, 0.9),
        Fixture.row(7, 7, 2, nil, nil, nil, nil, .recover, true, 2, 1.2, 0.9),
        Fixture.row(8, 8, 0, nil, nil, h, 0, .steady, false, 4, 3.0, 0.9),
        Fixture.row(8, 8, 1, h, 1, h, 1, .steady, false, 5, 6.2, 0.9),
        Fixture.row(8, 8, 2, h, 0, h, 1, .steady, false, 3, 4.8, 0.9),
        Fixture.row(8, 8, 3, h, 0, h, 0, .steady, false, 3, 2.7, 0.9),
        Fixture.row(9, 9, 0, nil, nil, h, 1, .go, false, 4, 5.9, 0.9),
        Fixture.row(9, 9, 1, h, 0, h, 0, .go, false, 3, 2.0, 0.9),
        Fixture.row(9, 9, 2, h, 1, h, 0, .go, false, 4, 3.6, 0.9),
        Fixture.row(11, 10, 0, nil, nil, h, 0, .care, true, 2, 2.9, 0.9),
        Fixture.row(11, 10, 1, h, 1, h, 1, .care, true, 4, 7.3, 0.9),
        Fixture.row(11, 10, 2, h, 1, h, 0, .care, true, 3, 4.1, 0.3),
        Fixture.row(13, 11, 0, nil, nil, h, 1, .steady, false, 4, 6.0, 0.9),
        Fixture.row(13, 11, 1, h, 0, h, 1, .steady, false, 3, 5.2, 0.9),
        Fixture.row(13, 11, 2, h, 1, h, 0, .steady, false, 4, 3.8, 0.9),
        Fixture.row(13, 11, 3, h, 0, h, 0, .steady, false, nil, 2.4, 0.9),
        Fixture.row(14, 12, 0, nil, nil, h, 0, .steady, true, 3, 2.6, 0.9),
        Fixture.row(14, 12, 1, h, 1, h, 0, .steady, true, 4, 4.9, 0.9),
        Fixture.row(14, 12, 2, h, 0, h, 1, .steady, true, 3, 4.3, 0.9),
        Fixture.row(15, 13, 0, nil, nil, h, 1, .steady, false, 1, 9.0, 0.9, .exogenous),
        Fixture.row(15, 13, 1, h, 1, h, 1, .steady, false, 5, 9.9, 0.9, .exogenous),
        Fixture.row(16, 14, 0, nil, nil, h, 0, .steady, false, 5, 0.0, 0.9, .truncated),
        Fixture.row(16, 14, 1, h, 0, h, 1, .steady, false, 1, 0.0, 0.9, .truncated),
        Fixture.row(17, 15, 0, nil, nil, h, 1, .steady, false, 5, 9.5, 0.9, .acute),
    ]

    static let nextDeviation: [String: Double] = [
        "c00": 0.05, "c01": -0.03, "c04": 0.08, "c05": -0.02, "c07": -0.10, "c08": 0.04,
        "c09": 0.01, "c11": -0.06, "c13": 0.07, "c14": 0.02, "c15": 0.30, "c16": -0.30, "c17": 0.25,
    ]
    static let morningDeviation: [String: Double] = [
        "c00": 0.02, "c01": -0.05, "c02": 0.01, "c04": 0.06, "c05": -0.04, "c07": -0.12,
        "c09": 0.03, "c11": -0.02, "c13": 0.05, "c14": -0.01,
    ]

    /// Python 输出（factor 由键给出）。
    struct Expected {
        let n: Int
        let estimate: Double
        let standardError: Double
        let csLower: Double
        let csUpper: Double
        let fixedNLower: Double
        let fixedNUpper: Double
    }

    // rating: n = 38, q = 10, dropped = []
    static let rating: [String: Expected] = [
        "walkLength": .init(n: 21, estimate: 1.9256893391729126, standardError: 0.17267356089063501, csLower: 1.380847762715566, csUpper: 2.4705309156302593, fixedNLower: 1.587255378744984, fixedNUpper: 2.264123299600841),
        "readingInterval": .init(n: 35, estimate: 0.4405042412246739, standardError: 0.16086091652895082, csLower: -0.05234356777212695, csUpper: 0.9333520502214747, fixedNLower: 0.12522263830782643, fixedNUpper: 0.7557858441415214),
        "interaction": .init(n: 21, estimate: 0.42219264972173237, standardError: 0.34145847945392716, csLower: -0.655220564442754, csUpper: 1.4996058638862186, fixedNLower: -0.2470536722237749, fixedNUpper: 1.0914389716672397),
    ]
    // heartRate: n = 36, q = 10, dropped = []
    static let heartRate: [String: Expected] = [
        "walkLength": .init(n: 20, estimate: 3.167304780604006, standardError: 0.3276402056645542, csLower: 2.12920992780735, csUpper: 4.205399633400662, fixedNLower: 2.5251417776141833, fixedNUpper: 3.8094677835938286),
        "readingInterval": .init(n: 33, estimate: 2.3550284210942136, standardError: 0.1276269204391297, csLower: 1.9631316396775893, csUpper: 2.746925202510838, fixedNLower: 2.1048842535757606, fixedNUpper: 2.6051725886126667),
        "interaction": .init(n: 20, estimate: 0.38000131058136755, standardError: 0.7287835947993702, csLower: -1.9290757974291195, csUpper: 2.689078418591855, fixedNLower: -1.0483882877490303, fixedNUpper: 1.8083909089117653),
    ]
    // distal: n = 10, q = 6, dropped = []
    static let distal: [String: Expected] = [
        "walkLength": .init(n: 5, estimate: -0.14757096494036498, standardError: 0.008868059549508922, csLower: -0.18340292838461586, csUpper: -0.1117390014961141, fixedNLower: -0.16495204227015897, fixedNUpper: -0.130189887610571),
        "readingInterval": .init(n: 6, estimate: 0.16340299049311155, standardError: 0.04955110177483411, csLower: -0.02761921400049469, csUpper: 0.35442519498671776, fixedNLower: 0.06628461562015794, fixedNUpper: 0.2605213653660652),
    ]

    static func check(_ actual: FactorEstimate?, _ expected: Expected?, factor: ExperimentFactor?, label: String) throws {
        let actual = try #require(actual, "\(label) 缺估计")
        let expected = try #require(expected)
        #expect(actual.factor == factor, "\(label)")
        #expect(actual.n == expected.n, "\(label) n")
        let pairs: [(String, Double, Double)] = [
            ("estimate", actual.estimate, expected.estimate),
            ("standardError", actual.standardError, expected.standardError),
            ("csLower", actual.csLower, expected.csLower),
            ("csUpper", actual.csUpper, expected.csUpper),
            ("fixedNLower", actual.fixedNLower, expected.fixedNLower),
            ("fixedNUpper", actual.fixedNUpper, expected.fixedNUpper),
        ]
        let scale = max(abs(expected.estimate), expected.standardError)
        for (name, a, e) in pairs {
            #expect(isApproximatelyEqual(a, e, tolerance: 1e-9 * scale), "\(label) \(name): \(a) vs \(e)")
        }
    }

    static func analysis() -> ExperimentAnalysis {
        let built = AnalysisFixture.build(table)
        return ExperimentAnalyzer.analyze(
            built.inputs(nextCycleDeviation: nextDeviation, morningDeviation: morningDeviation),
            asOf: ExperimentFixture.at(60 * 24 * 20)
        )
    }

    @Test("金标准：自评、心率、远端的估计 / SE / 置信序列 / 固定 n 区间与 Python 对拍（相对 1e-9）")
    func matchesPython() throws {
        let analysis = Self.analysis()
        #expect(analysis.totalUnits == 44)
        #expect(analysis.eligibleUnits == 39)

        let rating = try #require(analysis.rating)
        #expect(rating.status == .fitted)
        #expect(rating.n == 38)
        #expect(rating.droppedColumns.isEmpty)
        try Self.check(rating.main[.walkLength], Self.rating["walkLength"], factor: .walkLength, label: "rating walk")
        try Self.check(rating.main[.readingInterval], Self.rating["readingInterval"], factor: .readingInterval, label: "rating interval")
        try Self.check(rating.interaction, Self.rating["interaction"], factor: nil, label: "rating interaction")

        let heartRate = try #require(analysis.heartRate)
        #expect(heartRate.status == .fitted)
        #expect(heartRate.n == 36)
        try Self.check(heartRate.main[.walkLength], Self.heartRate["walkLength"], factor: .walkLength, label: "hr walk")
        try Self.check(heartRate.main[.readingInterval], Self.heartRate["readingInterval"], factor: .readingInterval, label: "hr interval")
        try Self.check(heartRate.interaction, Self.heartRate["interaction"], factor: nil, label: "hr interaction")

        let distal = try #require(analysis.distal)
        #expect(distal.status == .fitted)
        #expect(distal.n == 10)
        #expect(distal.interaction == nil)
        try Self.check(distal.main[.walkLength], Self.distal["walkLength"], factor: .walkLength, label: "distal walk")
        try Self.check(distal.main[.readingInterval], Self.distal["readingInterval"], factor: .readingInterval, label: "distal interval")

        // n 都 < 60：自评三态全是 observing；心率与远端方向全 unclear（即便心率的置信序列已排除 0）。
        #expect(rating.states == [.walkLength: .observing(n: 21, needed: 60), .readingInterval: .observing(n: 35, needed: 60)])
        #expect(heartRate.directions == [.walkLength: .unclear, .readingInterval: .unclear])
        #expect(try #require(heartRate.main[.readingInterval]).csLower > 0)
        #expect(distal.directions == [.walkLength: .unclear, .readingInterval: .unclear])
        #expect(rating.directions.isEmpty && heartRate.states.isEmpty)
        // 跨度 14 天 < 56：不做分窗；n < 150：不出调节。
        #expect(rating.recent.isEmpty && rating.decaying.isEmpty)
        #expect(analysis.moderators.isEmpty)
    }
}
