import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 周报 v2（Task 24，裁定 R-P7-30）：至多五句、按话题顺序；推送那条一定是第二句；门槛以下说「变化不够判断」；写清多少、持续多久。
@Suite("WeeklyDigestBuilder：五句的顺序与取舍、推送那条在第二句、门槛、规律性、实验、建议")
struct WeeklyDigestBuilderTests {

    typealias D = DigestFixtures
    typealias F = SeriesFixtures

    private static func topics(_ digest: WeeklyDigest) -> [DigestTopic] { digest.sentences.map(\.topic) }

    @Test("五句的顺序与 ≤ 5：必有的先放（第一句、推送那条、规律性、第一个实验因子、建议），再按话题顺序补可选的，满五句为止")
    func orderAndLimit() {
        let everything = D.inputs(
            pushed: D.hrvDown, others: [D.rhrUp, D.stepsDown],
            weeklyAction: .weeklyAction(actionKey: "W", variant: 1),
            experiments: [D.experiment("walkLength", .observing, needed: 316), D.experiment("readingInterval", .helps)]
        )
        let digest = WeeklyDigestBuilder.build(everything)
        #expect(digest.sentences.count == 5)
        #expect(Self.topics(digest) == [.weekVersusMonth, .meaningfulTrends, .sleepRegularity, .experiment, .oneSuggestion])
        #expect(digest.sentences[1].verdict == D.hrvDown.verdict)
        #expect(digest.pushedFindingKey == D.hrvDown.key)
        // 没有实验时腾出一个位置：给第二个话题的另一条。
        let roomForExtra = WeeklyDigestBuilder.build(D.inputs(pushed: D.hrvDown, others: [D.hrvDown, D.rhrUp]))
        #expect(Self.topics(roomForExtra) == [.weekVersusMonth, .meaningfulTrends, .meaningfulTrends, .sleepRegularity, .oneSuggestion])
        #expect(roomForExtra.sentences[2].verdict == D.rhrUp.verdict, "与推送同一身份的那条不再说一遍")
        // 没有推送：第二个话题的第一条是必有的，满五句时丢的是第二个实验因子。
        let noPush = WeeklyDigestBuilder.build(D.inputs(
            others: [D.rhrUp, D.stepsDown], experiments: [D.experiment("walkLength", .observing), D.experiment("readingInterval", .helps)]
        ))
        #expect(Self.topics(noPush) == [.weekVersusMonth, .meaningfulTrends, .sleepRegularity, .experiment, .oneSuggestion])
        #expect(noPush.sentences[1].verdict == D.rhrUp.verdict && noPush.pushedFindingKey == nil)
        #expect(noPush.sentences[3].verdict == .experiment(D.experiment("walkLength", .observing)))
        // 话题顺序永不倒退、第一句永远在。
        let order = Dictionary(uniqueKeysWithValues: DigestTopic.allCases.enumerated().map { ($1, $0) })
        for digest in [digest, roomForExtra, noPush] {
            #expect(zip(digest.sentences, digest.sentences.dropFirst()).allSatisfy { order[$0.topic]! <= order[$1.topic]! })
            #expect(digest.sentences.first?.topic == .weekVersusMonth)
        }
    }

    @Test("推送选中的发现一定在第二句（性质测试：随机的其余发现、实验、规律性、建议组合，200 例）")
    func pushedFindingIsSecondSentence() {
        var generator = SeededGenerator(seed: 20_260_925)
        let pool = [D.hrvDown, D.rhrUp, D.stepsDown]
        let withSRI = D.series()
        let withoutSRI = D.series(sri: { _ in nil })
        let limit = InsightsConstants.Digest.maximumSentences
        for _ in 0..<200 {
            let pushed = pool[Int(generator.next() % 3)]
            let others = (0..<Int(generator.next() % 4)).map { _ in pool[Int(generator.next() % 3)] }
            let experiments = (0..<Int(generator.next() % 3)).map { index in
                D.experiment(index == 0 ? "walkLength" : "readingInterval", ExperimentVerdict.allCases[Int(generator.next() % 4)])
            }
            let action: SuggestionFact? = generator.next() % 2 == 0 ? .weeklyAction(actionKey: "W", variant: 0) : nil
            let associations = generator.next() % 2 == 0 ? [D.association(.loggedAlcohol, effect: -0.12, strength: .clear)] : []
            let digest = WeeklyDigestBuilder.build(D.inputs(
                series: generator.next() % 2 == 0 ? withSRI : withoutSRI, pushed: pushed, others: others, weeklyAction: action,
                experiments: experiments, associations: associations
            ))
            #expect(digest.sentences.count <= limit)
            #expect(digest.sentences.count >= InsightsConstants.Digest.pushedFindingSentence)
            #expect(digest.sentences[InsightsConstants.Digest.pushedFindingSentence - 1] == DigestSentence(
                topic: .meaningfulTrends, verdict: pushed.verdict
            ))
            #expect(digest.pushedFindingKey == pushed.key)
            // 同一条发现不说两遍。
            let trendVerdicts = digest.sentences.filter { $0.topic == .meaningfulTrends }.map(\.verdict)
            #expect(Set(trendVerdicts.map { "\($0)" }).count == trendVerdicts.count)
        }
    }

    @Test("第一句：都不过门槛 → 变化不够判断（记最接近门槛的一项）；本周都没有数 → 数据还不够")
    func firstSentenceQuiet() {
        let quiet = WeeklyDigestBuilder.build(D.inputs(series: D.series(nights: { i, spec in
            spec.rhr = i >= 91 ? 53 : 52 + Double(i % 2) * 0.2
        })))
        #expect(quiet.sentences[0] == DigestSentence(topic: .weekVersusMonth, verdict: .notEnoughChangeToCall(metric: .sleepingHeartRate)))
        let empty = WeeklyDigestBuilder.build(D.inputs(series: D.series(
            nights: { i, spec in if i >= 91 { spec.hrv = nil; spec.rhr = nil; spec.tstHours = nil } }, steps: { $0 >= 91 ? nil : 8_000 }
        )))
        #expect(empty.sentences[0].verdict == .insufficientData(metric: .hrv))
    }

    @Test("第一句：取幅度比（|差| / 门槛）最大的一项；写清多少，连着几周同方向就说几周")
    func firstSentenceLargest() {
        // HRV 60 → 65（ln 差 0.080，比 1.07）；睡眠 RHR 52 → 55（差 3 bpm，比 1.5）→ 说睡眠 RHR。
        let digest = WeeklyDigestBuilder.build(D.inputs(series: D.series(nights: { i, spec in
            if i >= 91 { spec.hrv = 65; spec.rhr = 55 }
        })))
        guard case .changed(let metric, let direction, let magnitude, let unit, let weeks) = digest.sentences[0].verdict else {
            Issue.record("第一句应当是变化：\(digest.sentences[0])")
            return
        }
        #expect(metric == .sleepingHeartRate && direction == .higher && unit == .beatsPerMinute && weeks == 1)
        #expect(abs(magnitude - 3) < 1e-9)
        #expect(digest.charts.first == .sleepingHeartRate)
        // 高了两周：本周（对前四周）与上周（对它的前四周）都过门槛。
        let running = WeeklyDigestBuilder.build(D.inputs(series: D.series(nights: { i, spec in if i >= 84 { spec.rhr = 55 } })))
        guard case .changed(_, _, _, _, let runningWeeks) = running.sentences[0].verdict else {
            Issue.record("应当是变化")
            return
        }
        #expect(runningWeeks == 2)
        // HRV 的幅度是百分比。
        let hrv = WeeklyDigestBuilder.build(D.inputs(series: D.series(nights: { i, spec in if i >= 91 { spec.hrv = 54 } })))
        guard case .changed(.hrv, .lower, let percent, .percent, _) = hrv.sentences[0].verdict else {
            Issue.record("应当是 HRV 走低：\(hrv.sentences[0])")
            return
        }
        #expect(abs(percent - 10) < 1e-9)
        #expect(ReportRenderer.line(for: hrv.sentences[0], language: .en)
            == "This week your overnight heart rate variability averaged 10% lower than over the previous four weeks")
    }

    @Test("规律性：差 4 → 和平常差不多；差 6 → 说高 / 低；本周算不出 → 戴得不够；之前不到 4 周 → 不比")
    func sleepRegularity() {
        func regularity(_ thisWeek: Double?, history: Int = 8) -> DigestVerdict? {
            let series = D.series(sri: { day in
                day == D.lastDay ? thisWeek : (day >= D.lastDay - 7 * history ? 80 : nil)
            })
            return WeeklyDigestBuilder.build(D.inputs(series: series)).sentences.first { $0.topic == .sleepRegularity }?.verdict
        }
        #expect(regularity(84) == .notEnoughChangeToCall(metric: .sleepRegularity))
        #expect(regularity(86) == .changed(metric: .sleepRegularity, direction: .higher, magnitude: 6, unit: .sriPoints, weeks: 1))
        #expect(regularity(74) == .changed(metric: .sleepRegularity, direction: .lower, magnitude: 6, unit: .sriPoints, weeks: 1))
        #expect(regularity(nil) == .insufficientData(metric: .sleepRegularity))
        #expect(regularity(90, history: 3) == nil)
        #expect(ReportRenderer.line(for: DigestSentence(topic: .sleepRegularity, verdict: regularity(nil)!), language: .zhHans)
            == "这周戴得不够，算不出作息规律性")
    }

    @Test("实验：没有要报的因子 → 省略；四态各一句（读段数、还要多少）")
    func experiments() {
        #expect(!WeeklyDigestBuilder.build(D.inputs()).sentences.contains { $0.topic == .experiment })
        let lines = ExperimentVerdict.allCases.map { verdict in
            ReportRenderer.line(for: DigestSentence(topic: .experiment, verdict: .experiment(
                D.experiment("walkLength", verdict, units: 120, needed: verdict == .observing ? 316 : nil)
            )), language: .en)
        }
        #expect(lines == [
            "Your experiment on the walk break length looks like it helps so far (120 reading blocks)",
            "Your experiment on the walk break length shows probably no difference (120 reading blocks)",
            "Your experiment on the walk break length shows no visible difference or possibly the opposite (120 reading blocks)",
            "Your experiment on the walk break length is still watching: 120 reading blocks so far, roughly 316 needed to tell",
        ])
    }

    @Test("建议：周动作 W > clear 的关联 > 照这样保持；只有 suggestive 的关联不进建议")
    func suggestion() {
        func suggestion(_ inputs: WeeklyDigestInputs) -> DigestVerdict? {
            WeeklyDigestBuilder.build(inputs).sentences.last { $0.topic == .oneSuggestion }?.verdict
        }
        let clear = D.association(.loggedAlcohol, effect: -0.12, strength: .clear)
        let suggestive = D.association(.lateBedtime, effect: -0.2, strength: .suggestive)
        #expect(suggestion(D.inputs(weeklyAction: .weeklyAction(actionKey: "W", variant: 2), associations: [clear]))
            == .suggestion(.weeklyAction(actionKey: "W", variant: 2)))
        #expect(suggestion(D.inputs(associations: [suggestive, clear])) == .suggestion(.tryAssociation(.loggedAlcohol)))
        #expect(suggestion(D.inputs(associations: [suggestive])) == .suggestion(.keepGoing))
        #expect(suggestion(D.inputs()) == .suggestion(.keepGoing))
    }

    @Test("没有任何数据的新用户：周报只有「数据还不够」一句（不说照旧、不说戴得不够）")
    func newUser() {
        let digest = WeeklyDigestBuilder.build(WeeklyDigestInputs(
            weekIndex: D.weekIndex, days: D.week, series: F.inputs(appleData: false)
        ))
        #expect(digest.sentences == [DigestSentence(topic: .weekVersusMonth, verdict: .insufficientData(metric: .hrv))])
        #expect(digest.charts.isEmpty && digest.pushedFindingKey == nil)
        #expect(ReportRenderer.lines(for: digest, language: .zhHans) == ["数据还不够，这周还不能和前四周比"])
    }

    @Test("同一设备才比较：本周中换了 WHOOP、新设备的 RHR 高 18 bpm → 不说走高")
    func sameDeviceOnly() {
        let series = D.series(nights: { i, spec in if i >= 94 { spec.rhr = 70 } }, whoopChanges: [F.day(94)])
        let digest = WeeklyDigestBuilder.build(D.inputs(series: series))
        if case .changed(let metric, _, _, _, _) = digest.sentences[0].verdict {
            #expect(metric != .sleepingHeartRate, "\(digest.sentences[0])")
        }
        let naive = WeeklyDigestBuilder.build(D.inputs(series: D.series(nights: { i, spec in if i >= 94 { spec.rhr = 70 } })))
        guard case .changed(.sleepingHeartRate, .higher, _, _, _) = naive.sentences[0].verdict else {
            Issue.record("不按设备分段时会被新设备骗成「走高」：\(naive.sentences[0])")
            return
        }
    }

    @Test("确定性与编码：同一输入两次组装逐位相同（CanonicalJSON 字节）；往返相等；身体年龄不是周报的话题")
    func determinismAndCoding() throws {
        let inputs = D.inputs(
            pushed: D.rhrUp, others: [D.stepsDown], experiments: [D.experiment("readingInterval", .probablyNoDifference)]
        )
        let first = WeeklyDigestBuilder.build(inputs)
        let second = WeeklyDigestBuilder.build(inputs)
        #expect(try CanonicalJSON.encode(first) == CanonicalJSON.encode(second))
        #expect(try CanonicalJSON.decode(WeeklyDigest.self, from: CanonicalJSON.encode(first)) == first)
        #expect(!first.charts.contains(.bodyAge))
        #expect(ReportRenderer.lines(for: first, language: .en) == ReportRenderer.lines(for: second, language: .en))
    }
}
