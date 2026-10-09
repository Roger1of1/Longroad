import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 承接 docs/history/phase2-carryover.md 第二节第 3 条：周期、恢复、劳损三者的对齐只有这一份事实来源。
/// 这里的时间戳布局就是 `FeatureRow` 顶部对齐图的实例（WHOOP 模型，R-1-1）；若实机验证第 0 项
/// 推翻了它，改这里的布局与 `precedingDaytimeStrain` 的偏移，再让测试重新变绿。
@Suite("周期对齐：两个相邻周期的字段落位")
struct CycleAlignmentTests {

    private typealias F = WhoopShapedFixtures

    private func rows() throws -> [FeatureRow] {
        let first = try FeatureRow(
            cycle: F.cycle93845(), mainSleep: F.mainSleep93845(), recovery: F.recovery93845(),
            labels: []
        )
        let second = try FeatureRow(
            cycle: F.cycle93846(), mainSleep: F.mainSleep93846(), recovery: F.recovery93846(),
            labels: [.late]
        )
        return [first, second]
    }

    @Test("已闭合周期：recovery、主睡眠、strain 落在同一行，量纲已换算")
    func closedCycleFieldsLandOnOneRow() throws {
        let row = try rows()[0]
        let onset = try F.iso("2026-09-10T15:10:00Z")
        let wake = try F.iso("2026-09-10T23:00:00Z")
        #expect(row.cycleID == CycleID("93845"))
        #expect(row.cycleStart == onset)
        #expect(row.timezoneOffset == 8 * 3600)
        #expect(row.labels.isEmpty)
        // 清晨字段来自 scoredRecovery：rMSSD 61.5 ms 取自然对数
        let ln = try #require(row.lnRMSSD)
        #expect(abs(ln - log(61.5)) <= 1e-12)   // 同一 log 实现，只容浮点舍入
        #expect(row.sleepRHR == 52)
        #expect(row.spo2 == 96.3)
        #expect(row.skinTemp == 33.2)
        #expect(row.isScored)
        #expect(!row.isCalibrating)
        // 主睡眠字段来自 sleepPage 第一条（毫秒已在 VitalsCore 换成秒）
        #expect(row.sleepOnset == onset)
        #expect(row.sleepEnd == wake)
        #expect(row.totalSleepTime == 26_400)
        #expect(row.remTime == 6_600)
        #expect(row.slowWaveTime == 5_400)
        #expect(row.respiratoryRate == 14.2)
        // 劳损是该周期自己的白天（recovery 之后）
        #expect(row.strain == 14.2)
        #expect(row.hrvNoiseMultiplier == 1)
        #expect(row.rhrNoiseMultiplier == 1)
        // 本任务不填 Apple 字段
        #expect(row.steps == nil)
        #expect(row.walkingSpeed == nil)
        #expect(row.vo2Max == nil)
        #expect(row.standHours == nil)
    }

    @Test("进行中周期：清晨已打分但白天未结束，strain 为 nil，噪声倍数叠加")
    func openCycleHasRecoveryButNoStrain() throws {
        let row = try rows()[1]
        #expect(row.cycleID == CycleID("93846"))
        #expect(row.strain == nil)
        #expect(row.isScored)
        #expect(row.isCalibrating)
        #expect(row.sleepRHR == 54)
        let ln = try #require(row.lnRMSSD)
        #expect(abs(ln - log(58.0)) <= 1e-12)
        #expect(row.slowWaveTime == 1_500)
        // 慢波 25 分钟 ×4，校准期 ×4，叠加 ×16；RHR 只受校准期影响
        #expect(row.hrvNoiseMultiplier == 16)
        #expect(row.rhrNoiseMultiplier == 4)
        #expect(row.labels == [.late])
    }

    @Test("紧挨在 row[t] 那一夜之前的白天劳损是 rows[t−1].strain，不是同一行的")
    func precedingDaytimeStrainComesFromPreviousRow() throws {
        let rows = try rows()
        // 第二夜（09-11 23:30 入睡）之前的白天是周期 93845 的白天，strain 14.2
        #expect(FeatureRow.precedingDaytimeStrain(rows: rows, at: 1) == 14.2)
        // 第一行没有上一周期
        #expect(FeatureRow.precedingDaytimeStrain(rows: rows, at: 0) == nil)
        // 越界不崩
        #expect(FeatureRow.precedingDaytimeStrain(rows: rows, at: 2) == nil)
        #expect(FeatureRow.precedingDaytimeStrain(rows: rows, at: -1) == nil)
        // 反过来用同一行的 strain 就错了：那是这一夜之后的白天（这里还没累积完，是 nil）
        #expect(rows[1].strain != FeatureRow.precedingDaytimeStrain(rows: rows, at: 1))
    }

    @Test("时间顺序：主睡眠 → 醒来 → 白天 → 下次入睡 = 下一行的开始")
    func temporalOrderWithinAndAcrossRows() throws {
        let rows = try rows()
        let firstOnset = try #require(rows[0].sleepOnset)
        let firstWake = try #require(rows[0].sleepEnd)
        let secondOnset = try #require(rows[1].sleepOnset)
        #expect(rows[0].cycleStart == firstOnset)        // 周期以入睡划界
        #expect(firstOnset < firstWake)                  // 一夜
        #expect(firstWake < secondOnset)                 // 白天夹在醒来与下次入睡之间
        #expect(rows[1].cycleStart == secondOnset)       // 下一行从下次入睡开始
        let previousCycleEnd = try F.cycle93845().end
        #expect(previousCycleEnd == rows[1].cycleStart)  // 上一周期的 end 就是下一周期的 start
        // 小睡落在白天里，不是任何一行的主睡眠
        let nap = try F.nap93845()
        #expect(firstWake < nap.start && nap.end < secondOnset)
    }
}
