import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

/// 每档节奏的解析（阶段 4 计划 Task 10「回写个人节奏默认值」）：用户覆盖 > 已结论的赢家 > 规格 10.5 表。
@Suite("个人节奏默认值：结论回写、用户覆盖优先（规格 9.2、10.5）")
struct PersonalRhythmTests {
    static let tiers: [StatusTier?] = [.go, .steady, .care, .recover, nil]

    @Test("走动因子赢 10：四档走动都为 10，读段保留表值")
    func walkWinnerAppliesToEveryTier() {
        for tier in Self.tiers {
            let resolved = PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: [.walkLength: .fixedHigh])
            #expect(resolved.walkingMinutes == 10)
            #expect(resolved.readingMinutes == Rhythm.standard(for: tier).readingMinutes)
        }
        // 走动输（看不出差别）→ 四档走动都为 5，包括表里本是 10 的上坡与陡坡。
        for tier in Self.tiers {
            let resolved = PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: [.walkLength: .fixedLow])
            #expect(resolved == Rhythm(readingMinutes: Rhythm.standard(for: tier).readingMinutes, walkingMinutes: 5))
        }
    }

    @Test("间隔因子的赢家替换读段分钟、走动保留表值；随机中与回表的因子取表值")
    func intervalWinnerAndUnconcludedModes() {
        for tier in Self.tiers {
            let table = Rhythm.standard(for: tier)
            let short = PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: [.readingInterval: .fixedHigh])
            #expect(short == Rhythm(readingMinutes: 25, walkingMinutes: table.walkingMinutes))
            let long = PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: [.readingInterval: .fixedLow])
            #expect(long == Rhythm(readingMinutes: 50, walkingMinutes: table.walkingMinutes))
            for mode in [FactorMode.randomized, .tableDefault] {
                let modes: [ExperimentFactor: FactorMode] = [.walkLength: mode, .readingInterval: mode]
                #expect(PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: modes) == table)
            }
            #expect(PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: [:]) == table)
            #expect(PersonalRhythm.personalDefault(tier: tier, modes: [.readingInterval: .fixedHigh]) == short)
        }
    }

    @Test("用户覆盖优先于实验结论")
    func userOverrideWinsOverConclusion() {
        let custom = Rhythm(readingMinutes: 45, walkingMinutes: 7)
        let overrides = RhythmOverrides(steady: custom)
        let concluded: [ExperimentFactor: FactorMode] = [.walkLength: .fixedHigh, .readingInterval: .fixedHigh]
        #expect(PersonalRhythm.resolve(tier: .steady, userOverrides: overrides, modes: concluded) == custom)
        #expect(PersonalRhythm.resolve(tier: nil, userOverrides: overrides, modes: concluded) == custom, "缺档按 Steady 取覆盖")
        // 没覆盖的档照常用结论：走 10、读 25。
        #expect(PersonalRhythm.resolve(tier: .go, userOverrides: overrides, modes: concluded) == Rhythm(readingMinutes: 25, walkingMinutes: 10))
        // 覆盖只改其中一个分量时也整格取覆盖（用户定的是一对节奏，不与赢家拼接）。
        let halfOverride = RhythmOverrides(care: Rhythm(readingMinutes: 30, walkingMinutes: 6))
        #expect(PersonalRhythm.resolve(tier: .care, userOverrides: halfOverride, modes: concluded) == Rhythm(readingMinutes: 30, walkingMinutes: 6))
    }
}
