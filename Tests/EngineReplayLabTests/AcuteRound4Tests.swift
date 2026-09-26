import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// T11 第四轮（裁定 R-P7-C12，预注册见回放第 20.3 节）：18 格的形状、选择与判定的规则、新种子没用过。
@Suite("A3 第四轮（T11，裁定 R-P7-C12）")
struct AcuteRound4Tests {

    @Test("18 格：3-03、3-06、3-08 各 × 6 档倍数，编号按底格再按倍数；m = 1 的三格就是第三阶段的原格")
    func shape() {
        let cells = AcuteVariant.round4()
        #expect(cells.count == 18)
        #expect(cells.map(\.id) == (1...18).map { $0 < 10 ? "4-0\($0)" : "4-\($0)" })
        let stage3 = AcuteVariant.stage3(winner: AcuteVariant.stage2(winner: AcuteVariant.stage1()[1].tuning)[0].tuning)
        #expect(cells[0].tuning == stage3[2].tuning)
        #expect(cells[6].tuning == stage3[5].tuning)
        #expect(cells[12].tuning == stage3[7].tuning)
        let scales = Array(repeating: EngineParameters.AcuteScale.thresholdScaleCandidates, count: 3).flatMap { $0 }
        #expect(cells.map(\.tuning.thresholdScale) == scales)
        #expect(cells[0].summary == "3-03 × h 1.0")
        #expect(cells[17].summary == "3-08 × h 1.25")
        // 3-03 = z 基判据，3-06 = R1 补喂 + 皮温门，3-08 = 两者都开。
        #expect(cells[0].tuning.sleepWorsened != .fixedDeltas && !cells[0].tuning.feedUnconfirmedR1 && cells[0].tuning.gate == .current)
        #expect(cells[6].tuning.sleepWorsened == .fixedDeltas && cells[6].tuning.feedUnconfirmedR1 && cells[6].tuning.gate != .current)
        #expect(cells[12].tuning.sleepWorsened != .fixedDeltas && cells[12].tuning.feedUnconfirmedR1 && cells[12].tuning.gate != .current)
    }

    @Test("新确认种子 20261001–03 与调参、留出、smoke 的种子不相交；构成与 full 相同")
    func freshSeedsAreNew() {
        let fresh = Set(ReplayConfiguration.freshSeeds)
        #expect(fresh == [20_261_001, 20_261_002, 20_261_003])
        #expect(fresh.isDisjoint(with: ReplayConfiguration.tuningSeeds))
        #expect(fresh.isDisjoint(with: ReplayConfiguration.holdoutSeeds))
        #expect(fresh.isDisjoint(with: ReplayConfiguration.smoke.populationSeeds))
        #expect(ReplayConfiguration.fresh.usersPerSeed == ReplayConfiguration.full.usersPerSeed)
        #expect(ReplayConfiguration.fresh.dayRange == ReplayConfiguration.full.dayRange)
    }

    private func tally(
        red: Double, weeks: Double = 2, longTerm: Double = 0.5, broken: Int = 0, detected: Int, total: Int = 500
    ) -> AcuteVariantTally {
        var tally = AcuteVariantTally()
        tally.null.cusumDays = 36_525
        tally.null.behaviorDays = 36_525
        tally.null.longTermDays = 36_525
        tally.null.redEvents = Int((red * 100).rounded())
        tally.null.findingWeeks = Int((weeks * 100).rounded())
        tally.null.longTermFindings = [LongTermCategory(key: .sleepRHR, isImprovement: false): Int((longTerm * 100).rounded())]
        tally.numericallyBrokenUsers = broken
        tally.infections = DetectionTally(
            total: total, detected: detected, delays: Array(repeating: 2, count: detected), backgroundHits: 0
        )
        return tally
    }

    @Test("选择：红 > 3、推送 > 6、长期 > 2、有失效用户的格不可行；检出个数最多，同数取红更低，再取编号更小")
    func winnerRule() {
        let cells = AcuteVariant.round4()
        #expect(AcuteRound4.winner([
            (cells[0], tally(red: 2.4, detected: 388)),
            (cells[6], tally(red: 3.2, detected: 404)),              // 红超
            (cells[7], tally(red: 2.9, weeks: 3.2, detected: 403)),  // 推送 6.1 超
            (cells[8], tally(red: 2.9, longTerm: 2.1, detected: 402)),
            (cells[9], tally(red: 2.9, broken: 1, detected: 401)),
            (cells[10], tally(red: 2.95, detected: 399)),
            (cells[11], tally(red: 2.80, detected: 399)),            // 同数、红更低
            (cells[14], tally(red: 2.80, detected: 399)),            // 同数同红、编号更大
        ]) == cells[11])
        #expect(AcuteRound4.winner([(cells[6], tally(red: 3.2, detected: 404))]) == nil)
    }

    @Test("判定：(i) 赢家两组都过 → 采纳赢家；(ii) 否则 4-01 在新种子上过 → 采纳 4-01；(iii) 否则维持；检出按同批簇的个数对 V₀")
    func decisionRule() {
        let cells = AcuteVariant.round4()
        let winner = cells[9]
        let fallback = cells[0]
        func sets(
            winnerHoldout: AcuteVariantTally, winnerFresh: AcuteVariantTally, fallbackFresh: AcuteVariantTally
        ) -> (holdout: [AcuteTuning: AcuteVariantTally], fresh: [AcuteTuning: AcuteVariantTally]) {
            (
                [.legacy: tally(red: 3.19, detected: 393), winner.tuning: winnerHoldout, fallback.tuning: tally(red: 2.6, detected: 386)],
                [.legacy: tally(red: 3.0, detected: 380), winner.tuning: winnerFresh, fallback.tuning: fallbackFresh]
            )
        }
        var s = sets(
            winnerHoldout: tally(red: 3.1, detected: 395), winnerFresh: tally(red: 3.0, detected: 380),
            fallbackFresh: tally(red: 2.5, detected: 390)
        )
        #expect(AcuteRound4.decide(winner: winner, holdout: s.holdout, fresh: s.fresh) == .adoptWinner(winner))
        // 赢家在留出上红 3.16 > 3.15 → 不走 (i)；4-01 在新种子上过 → (ii)。
        s = sets(
            winnerHoldout: tally(red: 3.16, detected: 395), winnerFresh: tally(red: 3.0, detected: 380),
            fallbackFresh: tally(red: 2.5, detected: 380)
        )
        #expect(AcuteRound4.decide(winner: winner, holdout: s.holdout, fresh: s.fresh) == .adoptFallback(fallback))
        // 4-01 在新种子上少检出 1 个 → (iii)。
        s = sets(
            winnerHoldout: tally(red: 3.16, detected: 395), winnerFresh: tally(red: 3.0, detected: 380),
            fallbackFresh: tally(red: 2.5, detected: 379)
        )
        #expect(AcuteRound4.decide(winner: winner, holdout: s.holdout, fresh: s.fresh) == .keepProduction)
        // 没有赢家：直接看 (ii)。
        s = sets(
            winnerHoldout: tally(red: 3.0, detected: 400), winnerFresh: tally(red: 3.0, detected: 400),
            fallbackFresh: tally(red: 2.5, detected: 381)
        )
        #expect(AcuteRound4.decide(winner: nil, holdout: s.holdout, fresh: s.fresh) == .adoptFallback(fallback))
    }
}
