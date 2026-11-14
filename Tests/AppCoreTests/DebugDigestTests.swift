import Foundation
import Ingestion
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

@Suite("调试页：结算、场景六参数、事件、周期模型核对（实机验证第 0 项）")
struct DebugDigestTests {
    private let zone = TimeZone(secondsFromGMT: Int(Fixture.offset)) ?? .gmt

    private func value(_ rows: [DebugRow], _ label: String) -> String? {
        rows.first { $0.label == label }?.value
    }

    private func verdict(_ rows: [DebugRow], _ label: String) -> Bool? {
        rows.first { $0.label == label }?.verdict
    }

    @Test("结算行：周期、状态档、年龄行、微生命区间按 POSIX 数字格式")
    func settlementRows() throws {
        let rows = DebugDigest.settlementRows(try Fixture.settlement(statusTier: .care), timeZone: zone)
        #expect(value(rows, "周期") == "cycle-0")
        #expect(value(rows, "状态档") == "care")
        #expect(value(rows, "年龄行") == "比实际 −3 岁 (35–39)")
        #expect(value(rows, "微生命") == "0.30 [0.10, 0.50]")
        #expect(value(rows, "年龄区间（相对实际）") == "[-4.50, -1.50]")
        #expect(value(rows, "结算时刻") == "2026-03-01T07:30:00+08:00")
        #expect(DebugDigest.tierName(9) == "未知（9）")
    }

    @Test("场景行：六个参数（坡度、位置、天气、体型、精神头、姿态）与线稿态")
    func sceneRows() {
        let base = SceneParameters(
            slopeTier: .uphill, position: 0.4321, projectedPosition: nil, weather: nil, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.care, posture: .reading, keyframePhase: 0,
            sketch: [.dashedGround, .emptySky], figureOpacity: 0.85, subtitle: "等待 WHOOP 打分", ageLine: "",
            sceneVersion: SceneEngine.version
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: Fixture.at(day: 0, hour: 9), weatherTimeline: [], postureTimeline: [],
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        let rows = DebugDigest.sceneRows(snapshot, timeZone: zone)
        #expect(value(rows, "坡度") == "uphill（11°）")
        #expect(value(rows, "位置 u / 投影 û") == "0.432 / —")
        #expect(value(rows, "天气") == "空白")
        #expect(value(rows, "体型 κ / σ / ρ / 拄杖") == "0.150 / 1.000 / 0.700 / 否")
        #expect(value(rows, "精神头 ε / 仰角 / 抬脚 / 步频") == "0.60 / -3° / 0.60 / 0.90")
        #expect(value(rows, "姿态") == "reading")
        #expect(value(rows, "精神头读数") == "—", "LP4 Step C: no reading under the legacy policy")
        let capped = SpiritReading(source: .reported, band: .high, value: 5).capped(at: .steady)
        #expect(DebugDigest.spiritSummary(capped, timeZone: zone) == "reported steady 5 (capped from high)")
        #expect(DebugDigest.spiritSummary(SpiritReading(source: .unknown, noReport: .notReported), timeZone: zone) == "unknown notReported")
        #expect(value(rows, "线稿态") == "坡面虚线、天空空白")
        #expect(value(rows, "字幕") == "等待 WHOOP 打分")
    }

    @Test("事件行：最新在前；degraded 解出 key 与理由；结算事件解出触发与结果；长 detail 截断")
    func eventRows() throws {
        let degraded = try JSONEncoder().encode(DegradationDetail(key: "whoop.needsReauthorization", reason: "刷新被拒"))
        let settlement = try JSONEncoder().encode(SettlementEvent(trigger: "foreground", outcome: "settled"))
        let long = Data(String(repeating: "x", count: 500).utf8)
        let rows = DebugDigest.eventRows([
            EventLogSnapshot(recordedAt: Fixture.at(day: 0, hour: 8), cycleID: "c", kind: "settlement", detail: settlement),
            EventLogSnapshot(recordedAt: Fixture.at(day: 0, hour: 10), cycleID: "", kind: EventLogEntry.degradedKind, detail: degraded),
            EventLogSnapshot(recordedAt: Fixture.at(day: 0, hour: 9), cycleID: "c", kind: "engineRun", detail: long),
        ])
        #expect(rows.map(\.kind) == [EventLogEntry.degradedKind, "engineRun", "settlement"])
        #expect(rows.map(\.index) == [0, 1, 2])
        #expect(rows[0].summary == "whoop.needsReauthorization：刷新被拒")
        #expect(rows[0].isDegraded && !rows[1].isDegraded)
        #expect(rows[1].summary.count == DebugDigest.summaryLimit + 1 && rows[1].summary.hasSuffix("…"))
        #expect(rows[2].summary == "foreground → settled")
    }

    @Test("周期模型核对：文档模型成立的一天——进行中周期 start = 昨夜主睡眠 start、recovery 指向昨夜、上一周期 recovery 指向前夜")
    func cycleModelDocumentedDay() {
        let open = Fixture.cycle(startDay: 1, isOpen: true)
        let closed = Fixture.cycle(startDay: 0)
        let lastNight = Fixture.sleep(endDay: 1)
        let nightBefore = Fixture.sleep(endDay: 0)
        let nap = Fixture.sleep(endDay: 1, wakeHour: 15, hours: 0.5, id: "nap", isNap: true)
        let recoveries: [CycleID: RecoveryRecord] = [
            open.cycleID: recovery(open.cycleID, sleep: lastNight.sleepID),
            closed.cycleID: recovery(closed.cycleID, sleep: nightBefore.sleepID),
        ]
        let rows = CycleModelCheck.rows(cycles: [closed, open], sleeps: [nightBefore, lastNight, nap], recoveries: recoveries, timeZone: zone)
        #expect(verdict(rows, "最新周期是否进行中（end == null）") == true)
        #expect(value(rows, "最新周期 start − 主睡眠 start") == "0.0 分钟")
        #expect(verdict(rows, "最新周期 start − 主睡眠 start") == true)
        #expect(verdict(rows, "上一周期 end − 主睡眠 start") == true)
        #expect(verdict(rows, "最新周期 recovery 的 sleep_id == 昨夜主睡眠") == true)
        #expect(value(rows, "上一周期 recovery 指向")?.hasPrefix("前夜") == true)
        #expect(value(rows, "昨夜主睡眠")?.hasPrefix("sleep-1") == true, "小睡不算主睡眠")
    }

    @Test("周期模型核对：相反模型（周期 = 醒来 → 醒来）逐条标红；库空时给一句说明")
    func cycleModelOppositeDay() {
        // 相反模型：最新周期从今早 07:00 醒来开始，recovery 属周期末。
        let lastNight = Fixture.sleep(endDay: 1)
        let wakeCycle = CycleRecord(
            cycleID: CycleID("wake-1"), start: lastNight.end, end: nil, timezoneOffset: Fixture.offset,
            strain: nil, scoreState: .pendingScore, updatedAt: lastNight.end
        )
        let rows = CycleModelCheck.rows(
            cycles: [wakeCycle], sleeps: [lastNight],
            recoveries: [wakeCycle.cycleID: recovery(wakeCycle.cycleID, sleep: SleepID("tonight"))], timeZone: zone
        )
        #expect(verdict(rows, "最新周期 start − 主睡眠 start") == false)
        #expect(value(rows, "最新周期 start − 主睡眠 start") == "480.0 分钟")
        #expect(verdict(rows, "最新周期 recovery 的 sleep_id == 昨夜主睡眠") == false)

        let empty = CycleModelCheck.rows(cycles: [], sleeps: [], recoveries: [:], timeZone: zone)
        #expect(empty.count == 1 && empty[0].verdict == nil)
    }

    private func recovery(_ cycle: CycleID, sleep: SleepID) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: cycle, sleepID: sleep, scoreState: .scored, userCalibrating: false, restingHeartRate: 55,
            hrvRMSSD: 60, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: Fixture.at(day: 1, hour: 7.5)
        )
    }
}
