import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures

/// 动作库 `actions-v2`（阶段 7 Task 27，裁定 R-P7-36，审计第 15 项、缺陷 14）：A 的采纳对照个人近 28 天同时段基线、C 改为提前 M 分钟上床
///（钟点 = 60 日环形中位入睡 − M，采纳看次夜入睡），旧库的决定照旧判、照旧渲染。
@Suite("动作库 v2：A 的个人基线、C 提前上床（计划 Task 27）")
struct AdoptionV2Tests {

    @Test("A：触发日很低、今天只回到平常 → 不算采纳（均值回归不再被夸）；同一组数按 v1 的「前一日」对照会被判采纳")
    func walkMeanReversionIsNotAdoption() {
        let baseline = AdoptionJudge.walkStepsBaseline(Array(repeating: Double?(8_000), count: 28))
        #expect(baseline == 8_000)
        // 昨天（触发日）只有 3,000，今天回到平常的 8,000；N = 25 → 门槛 8,000 + 0.8 × 2,500 = 10,000。
        #expect(AdoptionJudge.walk(minutes: 25, adoptedWalkMinutes: 0, stepsWindowToday: 8_000, stepsBaseline: baseline) == .notAdopted)
        #expect(AdoptionJudge.walk(minutes: 25, adoptedWalkMinutes: 0, stepsWindowToday: 8_000, stepsWindowYesterday: 3_000) == .adopted)
    }

    @Test("A：今天 ≥ 基线 + 0.8 × N × 100 → 采纳（恰在门槛上也算）；会话里走够了不看步数")
    func walkAboveBaselineIsAdoption() {
        #expect(AdoptionJudge.walk(minutes: 25, adoptedWalkMinutes: 0, stepsWindowToday: 10_000, stepsBaseline: 8_000) == .adopted)
        #expect(AdoptionJudge.walk(minutes: 25, adoptedWalkMinutes: 0, stepsWindowToday: 9_999, stepsBaseline: 8_000) == .notAdopted)
        #expect(AdoptionJudge.walk(minutes: 25, adoptedWalkMinutes: 25, stepsWindowToday: nil, stepsBaseline: nil) == .adopted)
        let evidence = AdoptionJudge.walkEvidence(
            minutes: 25, adoptedWalkMinutes: 0, stepsWindowToday: 9_000, stepsBaseline: 8_000, baselineDays: 26
        )
        #expect(evidence == [
            "walkMinutes": 25, "adoptedWalkMinutes": 0, "baselineDays": 26, "stepsToday": 9_000, "stepsBaseline": 8_000,
            "stepsRequired": 10_000,
        ])
    }

    @Test("A：基线有数据的天 < 14 → 不可判；缺的天（nil、非有限）不算；中位按有数据的天")
    func walkBaselineNeedsFourteenDays() {
        let thirteen: [Double?] = Array(repeating: Double?(6_000), count: 13) + Array(repeating: Double?.none, count: 15)
        #expect(AdoptionJudge.walkStepsBaseline(thirteen) == nil)
        #expect(AdoptionJudge.walk(minutes: 25, adoptedWalkMinutes: 0, stepsWindowToday: 20_000, stepsBaseline: nil) == .unassessable)
        let fourteen: [Double?] = Array(repeating: Double?(6_000), count: 7) + Array(repeating: Double?(7_000), count: 7) + [nil, Double.nan]
        #expect(AdoptionJudge.walkStepsBaseline(fourteen) == 6_500)
    }

    @Test("C：钟点 = 60 日环形中位入睡 − M（跨午夜）；窗内主睡眠 < 14 夜为 nil；选中的 C 带着钟点")
    func extraSleepBedtimeClock() {
        let t = 100
        // 入睡 00:20（记在次日凌晨），M = 60 → 钟点 23:20。
        let late = F.series((t - 59)...t) { _, draft in draft.onset = 20 }
        let today = late[late.count - 1]
        let history = Array(late.dropLast())
        #expect(ActionParameterCalculator.extraSleepBedtime(today: today, history: history, minutes: 60) == 23 * 60 + 20)
        // 23:00 入睡、M = 90 → 21:30。
        let usual = F.series((t - 59)...t)
        #expect(ActionParameterCalculator.extraSleepBedtime(today: usual[usual.count - 1], history: Array(usual.dropLast()), minutes: 90) == 21 * 60 + 30)
        // 只有 13 夜有主睡眠。
        let sparse = F.series((t - 59)...t) { index, draft in if index < t - 12 { draft.onset = nil } }
        #expect(ActionParameterCalculator.extraSleepBedtime(today: sparse[sparse.count - 1], history: Array(sparse.dropLast()), minutes: 60) == nil)
    }

    @Test("C 的采纳：次夜入睡早于「中位 − M/2 + 15 分钟」才算；没有钟点或次夜无主睡眠 → 不可判；证据是比较用到的量")
    func extraSleepAdoption() {
        // 中位 23:00、M = 60 → 钟点 22:00、判据钟点 22:30；早于 22:45 才算。
        let clock = 22 * 60
        func night(_ onset: Int) -> SleepNight { F.night(day: 101, onset: onset) }
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: clock, nextNight: night(22 * 60 + 30)) == .adopted)
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: clock, nextNight: night(22 * 60 + 44)) == .adopted)
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: clock, nextNight: night(22 * 60 + 45)) == .notAdopted)
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: clock, nextNight: night(23 * 60)) == .notAdopted, "照常 23:00 睡不算")
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: nil, nextNight: night(21 * 60)) == .unassessable)
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: clock, nextNight: nil) == .unassessable)
        // 跨午夜：钟点 23:30、M = 60 → 判据 00:00；次夜 00:10 入睡（晚 10 分钟）算采纳。
        #expect(AdoptionJudge.extraSleep(minutes: 60, bedtimeMinuteOfDay: 23 * 60 + 30, nextNight: night(10)) == .adopted)
        #expect(AdoptionJudge.extraSleepEvidence(minutes: 60, bedtimeMinuteOfDay: clock, nextNight: night(23 * 60)) == [
            "extraSleepMinutes": 60, "bedtimeMinute": 1_320, "targetMinute": 1_350, "onsetMinute": 1_380, "lateMinutes": 30,
        ])
        #expect(AdoptionJudge.extraSleepEvidence(minutes: 60, bedtimeMinuteOfDay: nil, nextNight: night(23 * 60)) == ["extraSleepMinutes": 60])
    }

    @Test("C 的新措辞两种语言、M 取 30–90 都不超字幕小号；actions-v1 的旧决定按旧措辞重渲染；未知库标签退回存的文字")
    func extraSleepWording() {
        for minutes in stride(from: 30, through: 90, by: 10) {
            for variant in 0..<ActionConstants.Copy.extraSleep.count {
                let parameters = ActionParameters(extraSleepMinutes: minutes)
                let zh = ActionCopy.render(.extraSleep, parameters: parameters, variant: variant, language: .zhHans) ?? ""
                let en = ActionCopy.render(.extraSleep, parameters: parameters, variant: variant, language: .en) ?? ""
                #expect(zh.contains(String(minutes)) && en.contains(String(minutes)))
                #expect(!zh.contains("多睡") && !en.lowercased().contains("more sleep"))
                #expect(en.count <= 22, "\(en)")
            }
        }
        #expect(ActionConstants.Copy.templates(.extraSleep, library: ActionEngine.legacyLibraryTagV1) == ActionConstants.Copy.extraSleepV1)
        #expect(ActionConstants.Copy.templates(.walk, library: ActionEngine.legacyLibraryTagV1) == ActionConstants.Copy.walk)
        #expect(ActionCopy.catalog.contains { $0.key == "action.\(ActionID.extraSleep.rawValue).v1.0" })
    }

    @Test("W 的新来源（T18 的心肺通道）：步行心率或心率恢复的长期恶化单独成立也给 W；没有它们时与 1.1.0 相同")
    func weeklyAerobicFromCardioChannels() {
        func decide(_ declines: [FeatureKey]) -> WeeklyActionDecision {
            WeeklyActionSelector.decide(
                WeeklyActionInputs(
                    weekIndex: 30, deliverAt: Date(timeIntervalSince1970: 1_800_000_000), daysSinceFirstScored: 200, longTermActive: true,
                    aerobicDeclines: declines, lastQualifiedVO2At: Date(timeIntervalSince1970: 1_800_000_000 - 86_400), acuteActive: false
                ),
                issued: []
            )
        }
        for key in [FeatureKey.walkingHeartRate, .heartRateRecovery] {
            let decision = decide([key])
            #expect(decision.action == .weeklyAerobic && decision.sources == [.aerobicDecline], "\(key)")
        }
        #expect(decide([]).action == nil, "没有恶化、VO2 样本新鲜：不给 W")
    }
}
