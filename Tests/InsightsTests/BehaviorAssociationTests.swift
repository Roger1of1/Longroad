import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Insights

/// 行为关联（Task 25，裁定 R-P7-31）：每态 ≥ 5 天、没答不当否、OLS + 休息日 + 负荷、Newey–West、BH、实际意义门、clear / suggestive、共现、
/// 恒标「关联，未证实」、自我实验提议与排程、文案不出现因果词。
@Suite("BehaviorAssociationRunner：关联、多重比较、门、共现、提议")
struct BehaviorAssociationTests {

    static let start = LocalDay(year: 2026, month: 3, day: 1)
    static var asOf: LocalDay { start.adding(days: 119) }

    /// 120 天（第 0…119 天）的合成表：结局 = 基线噪声（种子固定的正态）+ 行为效应；负荷与休息日照常起伏。
    /// `behaviors(i)` 给第 i 天的行为（缺键 = 不知道）；`effect(i)` 给第 i 天次夜 HRV 的真实位移（ln）。
    static func days(
        count: Int = 120, seed: UInt64 = 7, noise: Double = 0.15,
        behaviors: (Int) -> [String: Bool], hrvEffect: (Int) -> Double = { _ in 0 }, feel: (Int) -> Double? = { _ in nil }
    ) -> [BehaviorDay] {
        var generator = SeededGenerator(seed: seed)
        func gaussian() -> Double {
            let u1 = max(Double(generator.next() >> 11) / Double(1 << 53), 1e-12)
            let u2 = Double(generator.next() >> 11) / Double(1 << 53)
            return (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
        }
        return (0..<count).map { i in
            let hrv = noise * gaussian() + hrvEffect(i)
            let rhr = 1.5 * gaussian()
            let sleep = 30 * gaussian()
            var outcomes: [AssociationOutcome: Double] = [.nextNightHRV: hrv, .nextNightSleepingHeartRate: rhr, .nextNightSleepDuration: sleep]
            if let value = feel(i) { outcomes[.nextMorningFeel] = value }
            return BehaviorDay(
                day: start.adding(days: i), behaviors: behaviors(i), outcomes: outcomes, isRestDay: i % 7 >= 5,
                load: 10 + 3 * sin(Double(i)), loadDayBefore: 10 + 3 * sin(Double(i - 1))
            )
        }
    }

    static let alcohol = BehaviorKey.loggedAlcohol.rawValue
    static let workout = BehaviorKey.workoutDay.rawValue

    @Test("每态 < 5 天 → 不评；总天数 < 30 → 不评；没有任何行为可评时返回空")
    func minimumDays() {
        let few = Self.days { i in [Self.alcohol: i < 4] }
        #expect(BehaviorAssociationRunner.evaluate(days: few, asOf: Self.asOf, behaviors: [Self.alcohol]).isEmpty)
        let five = Self.days { i in [Self.alcohol: i < 5] }
        #expect(BehaviorAssociationRunner.evaluate(days: five, asOf: Self.asOf, behaviors: [Self.alcohol]).count == 3)
        let short = Self.days(count: 29) { i in [Self.alcohol: i % 2 == 0] }
        #expect(BehaviorAssociationRunner.evaluate(days: short, asOf: short.last!.day, behaviors: [Self.alcohol]).isEmpty)
        #expect(BehaviorAssociationRunner.associations(days: [], asOf: Self.asOf, seed: 1).isEmpty)
    }

    @Test("没答案的日子不当「否」：只在答了的日子里比（有 / 无两组的天数之和 = 答了的天数）")
    func unansweredDaysExcluded() throws {
        // 前 60 天没答；后 60 天每 3 天答一次「是」、其余答「否」。
        let days = Self.days { i in i < 60 ? [:] : [Self.alcohol: i % 3 == 0] }
        let evaluation = try #require(BehaviorAssociationRunner.evaluate(days: days, asOf: Self.asOf, behaviors: [Self.alcohol]).first)
        #expect(evaluation.daysWith + evaluation.daysWithout == 60)
        #expect(evaluation.daysWith == 20)
    }

    @Test("OLS 的系数（手算）：均衡的 2×2×2 设计（行为、休息日、负荷 ±1）里行为的系数 = 两组均值之差；无噪声时逐项还原")
    func olsCoefficients() throws {
        var design: [[Double]] = []
        var response: [Double] = []
        for b in [0.0, 1.0] {
            for rest in [0.0, 1.0] {
                for z in [-1.0, 1.0] {
                    for replicate in 0..<3 {
                        design.append([1, b, rest, z])
                        let base: Double = 1 + 2 * b + 3 * rest
                        let jitter: Double = [0.3, -0.1, -0.2][replicate] * (b + 1)
                        response.append(base + 0.5 * z + jitter)
                    }
                }
            }
        }
        let fit = try #require(DailyNeweyWest.fit(design: design, response: response, dayIndex: Array(0..<design.count), lag: 7))
        let with = zip(design, response).filter { $0.0[1] == 1 }.map(\.1)
        let without = zip(design, response).filter { $0.0[1] == 0 }.map(\.1)
        let difference = with.reduce(0, +) / Double(with.count) - without.reduce(0, +) / Double(without.count)
        #expect(abs(fit.coefficients[1] - difference) < 1e-12)
        #expect(abs(fit.coefficients[2] - 3) < 1e-12 && abs(fit.coefficients[3] - 0.5) < 1e-12)
        #expect(fit.degreesOfFreedom == design.count - 4)
        let exactResponse: [Double] = design.map { row -> Double in
            let value: Double = 1 + 2 * row[1] + 3 * row[2]
            return value + 0.5 * row[3]
        }
        let exact = try #require(DailyNeweyWest.fit(design: design, response: exactResponse, dayIndex: Array(0..<design.count), lag: 7))
        #expect(zip(exact.coefficients, [1.0, 2, 3, 0.5]).allSatisfy { abs($0 - $1) < 1e-12 })
        // 共线（行为与休息日同一列）→ 解不出。
        #expect(DailyNeweyWest.fit(design: design.map { [$0[0], $0[1], $0[1]] }, response: response, dayIndex: Array(0..<design.count), lag: 7) == nil)
    }

    @Test("Benjamini–Hochberg：已知 p 列的 q 值（手算），按输入顺序；单调；坏值按 1")
    func benjaminiHochberg() {
        let q = BenjaminiHochberg.qValues([0.01, 0.04, 0.03, 0.005, 0.2])
        let expected = [0.025, 0.05, 0.05, 0.025, 0.2]
        #expect(zip(q, expected).allSatisfy { abs($0 - $1) < 1e-15 })
        #expect(BenjaminiHochberg.qValues([0.5, .nan, 0.01]) == [0.75, 1, 0.03])
        #expect(BenjaminiHochberg.qValues([]).isEmpty)
    }

    @Test("实际意义门：显著但太小（次夜 HRV 低 0.04 ln，噪声很小）→ 不报；够大（0.15 ln）→ 报、方向为低；q ≤ 0.05 为 clear")
    func practicalGateAndStrength() throws {
        let behaviors: (Int) -> [String: Bool] = { i in [Self.alcohol: i % 4 == 0] }
        let small = Self.days(noise: 0.01, behaviors: behaviors, hrvEffect: { $0 % 4 == 0 ? -0.04 : 0 })
        let smallHRV = try #require(BehaviorAssociationRunner.evaluate(days: small, asOf: Self.asOf, behaviors: [Self.alcohol]).first {
            $0.outcome == .nextNightHRV
        })
        #expect(smallHRV.qValue < 0.001 && !BehaviorAssociationRunner.isReported(smallHRV))
        let large = Self.days(behaviors: behaviors, hrvEffect: { $0 % 4 == 0 ? -0.15 : 0 })
        let association = try #require(BehaviorAssociationRunner.associations(days: large, asOf: Self.asOf, seed: 3).first {
            $0.outcome == .nextNightHRV
        })
        #expect(association.behavior == .loggedAlcohol && association.strength == .clear && association.effect < 0)
        #expect(association.unit == .percent && association.interval95.upperBound < 0)
        #expect(association.daysWith == 30 && association.daysWithout == 90)
        #expect(BehaviorAssociationRunner.strength(q: 0.03) == .clear && BehaviorAssociationRunner.strength(q: 0.07) == .suggestive)
        #expect(BehaviorAssociationRunner.strength(q: 0.11) == nil)
    }

    @Test("「训练特别重」调的是前一天的负荷（它本身就是当天的负荷过线，调当天的会把效应调掉）")
    func hardTrainingUsesDayBefore() throws {
        let key = BehaviorKey.hardTrainingDay.rawValue
        var days = Self.days(behaviors: { i in [key: i % 5 == 0] }, hrvEffect: { $0 % 5 == 0 ? -0.2 : 0 })
        // 当天负荷与行为完全一致（行为日 20、其余 10）；前一天的负荷照常起伏。
        days = days.map { day in
            BehaviorDay(
                day: day.day, behaviors: day.behaviors, outcomes: day.outcomes, isRestDay: day.isRestDay,
                load: day.behaviors[key] == true ? 20 : 10, loadDayBefore: day.loadDayBefore
            )
        }
        let evaluation = try #require(BehaviorAssociationRunner.evaluate(days: days, asOf: Self.asOf, behaviors: [key]).first {
            $0.outcome == .nextNightHRV
        })
        #expect(evaluation.effect < -0.15, "调前一天的负荷：效应还在")
    }

    @Test("共现：两个行为总一起出现 → φ = 1，互相列在 coOccursWith；标签恒为「关联，未证实」")
    func coOccurrenceAndLabel() throws {
        let days = Self.days(behaviors: { i in [Self.alcohol: i % 4 == 0, Self.workout: i % 4 == 0] }, hrvEffect: { $0 % 4 == 0 ? -0.2 : 0 })
        #expect(BehaviorAssociationRunner.phi(days, Self.alcohol, Self.workout) == 1)
        #expect(BehaviorAssociationRunner.phi(days, Self.alcohol, "missing") == nil)
        let associations = BehaviorAssociationRunner.associations(days: days, asOf: Self.asOf, seed: 3)
        let alcohol = try #require(associations.first { $0.behavior == .loggedAlcohol && $0.outcome == .nextNightHRV })
        #expect(alcohol.coOccursWith == [.workoutDay])
        #expect(associations.allSatisfy { $0.label == .associationNotProven })
        // φ 的手算：n11 = 1, n10 = 1, n01 = 0, n00 = 2 → (2 − 0) / √(2·2·1·3) = 2 / √12。
        let small = [(true, true), (true, false), (false, false), (false, false)].enumerated().map { index, pair in
            BehaviorDay(day: Self.start.adding(days: index), behaviors: ["a": pair.0, "b": pair.1], outcomes: [:], isRestDay: false, load: 1, loadDayBefore: 1)
        }
        #expect(abs((BehaviorAssociationRunner.phi(small, "a", "b") ?? 0) - 2 / 12.0.squareRoot()) < 1e-15)
    }

    @Test("窗 120 天：窗外的日子不进回归；次晨感觉要窗里 ≥ 20 个打卡才评")
    func windowAndFeelGate() {
        let old = Self.days(count: 240) { i in [Self.alcohol: i % 4 == 0] }
        let asOf = Self.start.adding(days: 239)
        let evaluation = BehaviorAssociationRunner.evaluate(days: old, asOf: asOf, behaviors: [Self.alcohol]).first
        #expect(evaluation.map { $0.daysWith + $0.daysWithout } == 120)
        let nineteen = Self.days(behaviors: { i in [Self.alcohol: i % 4 == 0] }, feel: { $0 < 19 ? 3 : nil })
        #expect(!BehaviorAssociationRunner.evaluate(days: nineteen, asOf: Self.asOf, behaviors: [Self.alcohol]).contains { $0.outcome == .nextMorningFeel })
        let twenty = Self.days(behaviors: { i in [Self.alcohol: i % 2 == 0] }, feel: { $0 < 40 ? Double(3 + $0 % 2) : nil })
        #expect(BehaviorAssociationRunner.evaluate(days: twenty, asOf: Self.asOf, behaviors: [Self.alcohol]).contains { $0.outcome == .nextMorningFeel })
    }

    @Test("提议：所需天数 = ⌈1.2 · 2(z₀.₉₇₅ + z₀.₈)²σ²/δ²⌉；排程：同种子逐位相同、每对里一有一无、块长 3、从次日起连着排")
    func proposalAndSchedule() throws {
        let z = 1.959963984540054 + 0.8416212335729143
        #expect(SelfExperimentPlanner.daysNeeded(effect: -0.1, residualSD: 0.2) == Int((1.2 * 2 * z * z * 0.04 / 0.01).rounded(.up)))
        #expect(SelfExperimentPlanner.daysNeeded(effect: 0, residualSD: 0.2) == nil)
        let proposal = try #require(SelfExperimentPlanner.proposal(
            behavior: .loggedAlcohol, outcome: .nextNightHRV, effect: -0.1, residualSD: 0.2, startDay: Self.asOf.adding(days: 1), seed: 42
        ))
        #expect(proposal.blockLengthDays == 3 && InsightsConstants.Associations.proposalBlockDays.contains(proposal.blockLengthDays))
        #expect(proposal.schedule.count % 2 == 0 && proposal.schedule.count * 3 >= proposal.estimatedDaysNeeded)
        #expect(proposal.schedule.first?.days.lowerBound == Self.asOf.adding(days: 1))
        for pair in stride(from: 0, to: proposal.schedule.count, by: 2) {
            #expect(proposal.schedule[pair].withBehavior != proposal.schedule[pair + 1].withBehavior)
        }
        for (earlier, later) in zip(proposal.schedule, proposal.schedule.dropFirst()) {
            #expect(later.days.lowerBound == earlier.days.upperBound.adding(days: 1))
            #expect(LocalDay.days(from: earlier.days.lowerBound, to: earlier.days.upperBound) == 2)
        }
        let again = SelfExperimentPlanner.proposal(
            behavior: .loggedAlcohol, outcome: .nextNightHRV, effect: -0.1, residualSD: 0.2, startDay: Self.asOf.adding(days: 1), seed: 42
        )
        #expect(again == proposal)
        let other = SelfExperimentPlanner.proposal(
            behavior: .loggedAlcohol, outcome: .nextNightHRV, effect: -0.1, residualSD: 0.2, startDay: Self.asOf.adding(days: 1), seed: 43
        )
        #expect(other?.schedule.map(\.withBehavior) != proposal.schedule.map(\.withBehavior), "换种子换排程")
    }

    @Test("行为定义：步数多（近 60 天中位 + 2,000）、晚锻炼（入睡前 3 小时内结束）、睡得少（< 6 小时）、训练特别重（第 90 百分位）；不知道的不写")
    func behaviorDefinitions() throws {
        let onset = Date(timeIntervalSince1970: 1_800_000_000)
        let facts = (0..<70).map { i in
            BehaviorDayFacts(
                day: Self.start.adding(days: i), isRestDay: false, steps: i == 69 ? 10_000 : (i == 68 ? 9_999 : 8_000),
                whoopDayKnown: i != 67, workoutEnds: i == 69 ? [onset.addingTimeInterval(-2.9 * 3_600)] : (i == 68 ? [onset.addingTimeInterval(-3 * 3_600)] : []),
                naps: i == 69 ? 1 : 0, priorNightSleepHours: i == 69 ? 5.9 : (i == 68 ? 6 : nil), strain: Double(i % 30),
                strainDayBefore: nil, alcohol: i == 69 ? true : nil, lateCaffeine: nil, nextNightOnset: onset,
                nextNightLate: i == 69 ? true : nil, nextNightHRVDeviation: -0.1, nextNightRHRDeviation: 1, nextNightSleepHours: 7,
                nextMorningFeel: i == 69 ? 4 : nil
            )
        }
        let table = BehaviorDays.table(facts)
        let last = try #require(table.last)
        let previous = table[68]
        #expect(last.behaviors["highStepDay"] == true && previous.behaviors["highStepDay"] == false)
        #expect(last.behaviors["lateWorkout"] == true && previous.behaviors["lateWorkout"] == false)
        #expect(last.behaviors["workoutDay"] == true && last.behaviors["napDay"] == true)
        #expect(table[67].behaviors["workoutDay"] == nil, "WHOOP 没打分的那天锻炼与小睡都是不知道")
        #expect(last.behaviors["shortSleep"] == true && previous.behaviors["shortSleep"] == false && table[10].behaviors["shortSleep"] == nil)
        // 负荷 i % 30：之前 60 天的第 90 百分位 = 26.1；第 69 天 = 9 → 否；第 59 天 = 29 → 是（它之前只有 59 个值、够 30）。
        #expect(last.behaviors["hardTrainingDay"] == false && table[59].behaviors["hardTrainingDay"] == true)
        #expect(table[20].behaviors["hardTrainingDay"] == nil, "之前不到 30 个负荷值")
        #expect(last.behaviors["loggedAlcohol"] == true && previous.behaviors["loggedAlcohol"] == nil)
        #expect(last.behaviors["lateBedtime"] == true && previous.behaviors["lateBedtime"] == nil)
        #expect(last.outcomes == [.nextNightHRV: -0.1, .nextNightSleepingHeartRate: 1, .nextNightSleepDuration: 420, .nextMorningFeel: 4])
        #expect(table[10].behaviors["highStepDay"] == nil, "之前不到 14 个步数")
    }

    @Test("句子两种语言、过三张禁用表、不出现「导致」「因为」一类因果词；数字只来自占位符；关联句写清多少天、多少、方向")
    func copy() throws {
        let entries = ReportRenderer.catalog().filter { $0.key.hasPrefix("association.") }
        #expect(entries.count >= 9 * 2 + 4 + 5)
        for entry in entries {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
                let lower = text.lowercased()
                for term in ReportCopy.causalTerms(language) {
                    if language == .en {
                        let words = lower.split { !$0.isLetter }.map(String.init)
                        let hit = term.contains(" ") ? lower.contains(term) : words.contains(term)
                        #expect(!hit, "\(entry.key) 含因果词 \(term)")
                    } else {
                        #expect(!text.contains(term), "\(entry.key) 含因果词 \(term)")
                    }
                }
            }
        }
        let days = Self.days(behaviors: { i in [Self.alcohol: i % 4 == 0] }, hrvEffect: { $0 % 4 == 0 ? -0.15 : 0 })
        let association = try #require(BehaviorAssociationRunner.associations(days: days, asOf: Self.asOf, seed: 3).first {
            $0.outcome == .nextNightHRV
        })
        let en = ReportRenderer.lines(for: association, language: .en)
        let percent = ReportNumber.text(abs(association.effect), fractionDigits: 0)
        #expect(en[0] == "On the 30 days you logged alcohol, your overnight heart rate variability that night was \(percent)% lower on average")
        #expect(en[1] == "Associated, not proven")
        #expect(en.last?.hasPrefix("To check it, try ") == true)
        let zh = ReportRenderer.lines(for: association, language: .zhHans)
        #expect(zh[0] == "在 30 个你记了饮酒的日子，你当晚的夜间心率变异性平均低 \(percent)%")
        #expect(zh[1] == "关联，未证实")
        #expect((en + zh).allSatisfy { !$0.contains("{") })
    }

    @Test("确定性与编码：同一输入两次运行逐位相同（含 CanonicalJSON 字节）；一次运行的事件载荷往返相等")
    func determinismAndCoding() throws {
        let days = Self.days(behaviors: { i in [Self.alcohol: i % 4 == 0, Self.workout: i % 3 == 0] }, hrvEffect: { $0 % 4 == 0 ? -0.15 : 0 })
        let first = BehaviorAssociationRunner.associations(days: days, asOf: Self.asOf, seed: 9)
        let second = BehaviorAssociationRunner.associations(days: days.reversed(), asOf: Self.asOf, seed: 9)
        #expect(!first.isEmpty && first == second)
        let run = BehaviorAssociationRun(weekIndex: 300, asOf: Self.asOf, evaluatedPairs: 6, associations: first)
        #expect(try CanonicalJSON.encode(run) == CanonicalJSON.encode(BehaviorAssociationRun(
            weekIndex: 300, asOf: Self.asOf, evaluatedPairs: 6, associations: second
        )))
        #expect(try CanonicalJSON.decode(BehaviorAssociationRun.self, from: CanonicalJSON.encode(run)) == run)
    }
}
