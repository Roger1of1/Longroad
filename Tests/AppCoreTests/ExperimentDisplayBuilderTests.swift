import Experiment
import Foundation
import Testing
@testable import AppCore

/// 方法页的实验显示（阶段 6 Task 12，裁定 R-P6-13；规格 9.3）：分析态原样进显示、模式优先、缺键按 0/60、关闭仍列结论、衰减提示。纯函数。
@Suite("实验显示：四态原样、模式优先、缺键、关闭、衰减（阶段 6 Task 12）")
struct ExperimentDisplayBuilderTests {

    static let asOf = Fixture.at(day: 63, hour: 0)
    static let concluded = Fixture.at(day: 56, hour: 0)

    static func rating(
        _ states: [ExperimentFactor: FactorState], decaying: [ExperimentFactor: Bool] = [:]
    ) -> OutcomeAnalysis {
        OutcomeAnalysis(
            outcome: .rating, n: 120, main: [:], interaction: nil, states: states, directions: [:], recent: [:],
            decaying: decaying, droppedColumns: [], status: .fitted
        )
    }

    static func analysis(_ rating: OutcomeAnalysis?) -> ExperimentAnalysis {
        ExperimentAnalysis(asOf: asOf, totalUnits: 120, eligibleUnits: 110, rating: rating, heartRate: nil, distal: nil, moderators: [])
    }

    static func statuses(_ display: ExperimentDisplay) -> [ExperimentFactor: ExperimentFactorDisplay.Status] {
        Dictionary(uniqueKeysWithValues: display.factors.map { ($0.factor, $0.status) })
    }

    @Test("四态：observing(12, 60) / helps / noDifferenceOrHarm / probablyNoDifference 原样进显示，「还在观察」带原因；因子按 ExperimentFactor 顺序、带分析截止")
    func statesPassThrough() {
        let lifecycle = ExperimentLifecycleState.initial
        let first = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating([.walkLength: .observing(n: 12, needed: 60), .readingInterval: .helps])),
            lifecycle: lifecycle, enabled: true
        )
        #expect(first.availability == .running)
        #expect(first.analyzedAt == Self.asOf)
        #expect(first.factors.map(\.factor) == ExperimentFactor.allCases)
        #expect(first.factors.map(\.status) == [.observing(n: 12, needed: 60), .helps])

        let second = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating([.walkLength: .noDifferenceOrHarm, .readingInterval: .probablyNoDifference])),
            lifecycle: lifecycle, enabled: true
        )
        #expect(second.factors.map(\.status) == [.noDifferenceOrHarm, .probablyNoDifference])

        let reasons = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating([
                .walkLength: .observing(n: 90, needed: 60, reason: .attrition),
                .readingInterval: .observing(n: 75, needed: 60, reason: .notEnoughDays),
            ])),
            lifecycle: lifecycle, enabled: true
        )
        #expect(reasons.factors.map(\.status) == [
            .observing(n: 90, needed: 60, reason: .attrition), .observing(n: 75, needed: 60, reason: .notEnoughDays),
        ])
    }

    @Test("模式优先：fixedHigh、fixedLow → settled（带定案日）；tableDefault → backToTable；分析里的态不再显示")
    func modeTakesPrecedence() {
        let lifecycle = ExperimentLifecycleState(
            modes: [.walkLength: .fixedHigh, .readingInterval: .fixedLow],
            concludedAt: [.walkLength: Self.concluded, .readingInterval: Self.asOf]
        )
        let analysis = Self.analysis(Self.rating([.walkLength: .helps, .readingInterval: .probablyNoDifference]))
        let settled = ExperimentDisplayBuilder.build(analysis: analysis, lifecycle: lifecycle, enabled: true)
        #expect(settled.availability == .running)
        #expect(settled.factors.map(\.status) == [
            .settled(.fixedHigh, since: Self.concluded), .settled(.fixedLow, since: Self.asOf),
        ])

        let returned = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating([.walkLength: .observing(n: 300, needed: 60)])),
            lifecycle: ExperimentLifecycleState(modes: [.walkLength: .tableDefault], concludedAt: [.walkLength: Self.concluded]),
            enabled: true
        )
        #expect(Self.statuses(returned)[.walkLength] == .backToTable(since: Self.concluded))
        #expect(Self.statuses(returned)[.readingInterval] == .observing(n: 0, needed: 60), "另一个因子照常取分析态")
    }

    @Test("缺键：rating 为 nil 或 states 缺该因子 → observing(0, 60)（显示门槛取常量）")
    func missingKeysObserveFromZero() {
        let none = ExperimentDisplayBuilder.build(analysis: Self.analysis(nil), lifecycle: .initial, enabled: true)
        #expect(none.availability == .running)
        #expect(none.factors.map(\.status) == [.observing(n: 0, needed: 60), .observing(n: 0, needed: 60)])
        #expect(ExperimentConstants.Analysis.displayThreshold == 60)

        let partial = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating([.readingInterval: .helps])), lifecycle: .initial, enabled: true
        )
        #expect(partial.factors.map(\.status) == [.observing(n: 0, needed: 60), .helps])
    }

    @Test("关闭：enabled false → off，已定案与回表的因子仍显示结论，还在随机化的不列；开着但没有周分析 → notStarted，同样只列结论")
    func offStillShowsConclusions() {
        let lifecycle = ExperimentLifecycleState(modes: [.readingInterval: .fixedLow], concludedAt: [.readingInterval: Self.concluded])
        let analysis = Self.analysis(Self.rating([.walkLength: .helps, .readingInterval: .helps]))
        let off = ExperimentDisplayBuilder.build(analysis: analysis, lifecycle: lifecycle, enabled: false)
        #expect(off == ExperimentDisplay(availability: .off, factors: [
            ExperimentFactorDisplay(factor: .readingInterval, status: .settled(.fixedLow, since: Self.concluded), recentlyWeakening: false),
        ]))
        #expect(ExperimentDisplayBuilder.build(analysis: nil, lifecycle: .initial, enabled: false) == ExperimentDisplay(availability: .off))

        let notStarted = ExperimentDisplayBuilder.build(analysis: nil, lifecycle: lifecycle, enabled: true)
        #expect(notStarted.availability == .notStarted && notStarted.analyzedAt == nil)
        #expect(notStarted.factors.map(\.factor) == [.readingInterval])
        #expect(ExperimentDisplayBuilder.build(analysis: nil, lifecycle: .initial, enabled: true) == ExperimentDisplay(availability: .notStarted))

        let unavailable = ExperimentDisplayBuilder.unavailable(lifecycle: lifecycle)
        #expect(unavailable.availability == .unavailable && unavailable.factors.map(\.factor) == [.readingInterval])
    }

    @Test("衰减：decaying true → recentlyWeakening（近 4 周减弱）；缺键或 false → 不标")
    func decayingMarksWeakening() {
        let display = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating(
                [.walkLength: .observing(n: 140, needed: 60, reason: .decaying), .readingInterval: .probablyNoDifference],
                decaying: [.walkLength: true, .readingInterval: false]
            )),
            lifecycle: .initial, enabled: true
        )
        #expect(display.factors.map(\.recentlyWeakening) == [true, false])
        let unmarked = ExperimentDisplayBuilder.build(
            analysis: Self.analysis(Self.rating([.walkLength: .helps])), lifecycle: .initial, enabled: true
        )
        #expect(unmarked.factors.allSatisfy { !$0.recentlyWeakening })
    }
}
