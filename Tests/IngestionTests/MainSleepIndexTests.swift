import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// `MainSleepIndex` 必须与逐周期调 `DayBoundary.mainSleep(for:recovery:in:)` 逐项相等——比较的是整条
/// `SleepRecord`（同号不同内容的睡眠也分得出），不只是 sleepID。
@Suite("主睡眠配对索引")
struct MainSleepIndexTests {

    private let tolerance = DayBoundary.onsetTolerance
    /// 第 0 天 23:00 UTC，再加 0.3 秒：让 `start ± 容差` 的浮点差落在舍入边界附近。
    private let base = EngineFixtures.date(day: 0, hour: 23).addingTimeInterval(0.3)

    private func cycle(_ id: String, at start: Date) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: start, end: start.addingTimeInterval(86_400), timezoneOffset: 0,
            strain: 10, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    /// `marker` 写进 `totalSleepTime`：同号的两条睡眠靠它区分是哪一条被选中。
    private func sleep(_ id: String, at start: Date, isNap: Bool = false, marker: Double = 0) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: start, end: start.addingTimeInterval(8 * 3600), timezoneOffset: 0,
            isNap: isNap, scoreState: .scored, totalSleepTime: marker, remTime: nil, slowWaveTime: nil,
            awakeTime: nil, respiratoryRate: nil, sleepNeeded: nil, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func recovery(cycle: String, sleep: String) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID(sleep), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 50, hrvRMSSD: 60, spo2Percentage: 96, skinTempCelsius: 33, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    /// 每个周期、recovery 取 nil 与给定值两种，索引与逐周期调用逐项比较；返回不一致的条数。
    private func disagreements(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord]
    ) -> Int {
        let index = MainSleepIndex(sleeps: sleeps)
        var count = 0
        for cycle in cycles {
            for recovery in [nil, recoveries[cycle.cycleID]] {
                let expected = DayBoundary.mainSleep(for: cycle, recovery: recovery, in: sleeps)
                if index.mainSleep(for: cycle, recovery: recovery) != expected { count += 1 }
            }
        }
        return count
    }

    @Test("手工边界：容差恰好 1800 s 算、多 1 ms 不算；两侧等距按 sleepID；同号同距按数组顺序；小睡只在 recovery 指向时算")
    func handPickedEdges() {
        let c = cycle("c", at: base)
        let onEdge = sleep("edge", at: base.addingTimeInterval(tolerance))
        let pastEdge = sleep("past", at: base.addingTimeInterval(tolerance + 0.001))
        let beforeB = sleep("b", at: base.addingTimeInterval(-600))
        let afterA = sleep("a", at: base.addingTimeInterval(600))
        let firstTwin = sleep("t", at: base.addingTimeInterval(-300), marker: 1)
        let secondTwin = sleep("t", at: base.addingTimeInterval(300), marker: 2)
        let nap = sleep("nap", at: base, isNap: true)

        let cases: [[SleepRecord]] = [
            [onEdge], [pastEdge], [pastEdge, onEdge],
            [beforeB, afterA], [afterA, beforeB],
            [firstTwin, secondTwin], [secondTwin, firstTwin],
            [nap], [nap, onEdge],
            [],
        ]
        for sleeps in cases {
            let recoveries: [CycleID: RecoveryRecord] = [c.cycleID: recovery(cycle: "c", sleep: "nap")]
            #expect(disagreements(cycles: [c], sleeps: sleeps, recoveries: recoveries) == 0)
        }
        // 钉住几个具体答案（不只是「与原实现一致」）。
        #expect(MainSleepIndex(sleeps: [onEdge]).mainSleep(for: c, recovery: nil)?.sleepID == SleepID("edge"))
        #expect(MainSleepIndex(sleeps: [pastEdge]).mainSleep(for: c, recovery: nil) == nil)
        #expect(MainSleepIndex(sleeps: [beforeB, afterA]).mainSleep(for: c, recovery: nil)?.sleepID == SleepID("a"))
        #expect(MainSleepIndex(sleeps: [secondTwin, firstTwin]).mainSleep(for: c, recovery: nil)?.totalSleepTime == 2)
        #expect(MainSleepIndex(sleeps: [nap]).mainSleep(for: c, recovery: nil) == nil)
        #expect(MainSleepIndex(sleeps: [nap]).mainSleep(for: c, recovery: recovery(cycle: "c", sleep: "nap")) == nap)
        // recovery 指向不存在的睡眠：回退到入睡时刻配对。
        #expect(MainSleepIndex(sleeps: [onEdge]).mainSleep(for: c, recovery: recovery(cycle: "c", sleep: "ghost")) == onEdge)
        // recovery 指向的号有两条：取数组里先出现的那条（与 `first(where:)` 一致）。
        #expect(MainSleepIndex(sleeps: [secondTwin, firstTwin]).mainSleep(for: c, recovery: recovery(cycle: "c", sleep: "t")) == secondTwin)
    }

    @Test("随机性质：600 组随机周期 / 睡眠 / recovery（并列、小睡、重复号、悬空 recovery、容差边界、乱序），索引与逐周期调用逐项相等")
    func randomizedAgreement() {
        var generator = SeededGenerator(seed: 0x5EED_2026)
        let edgeOffsets: [TimeInterval] = [
            0, 1, -1, 300, -300, 900, -900, 1799.999, -1799.999, tolerance, -tolerance,
            tolerance + 0.001, -(tolerance + 0.001), tolerance + 1, -(tolerance + 1), 3 * 3600, -3 * 3600,
        ]
        let idPool = ["a", "b", "c", "d", "e"]
        var totalChecked = 0
        var totalDisagreements = 0

        for _ in 0..<600 {
            let cycleCount = Int.random(in: 1...12, using: &generator)
            var cycles: [CycleRecord] = []
            var sleeps: [SleepRecord] = []
            var recoveries: [CycleID: RecoveryRecord] = [:]
            for day in 0..<cycleCount {
                let jitter = Bool.random(using: &generator)
                    ? edgeOffsets.randomElement(using: &generator) ?? 0
                    : Double.random(in: -7200...7200, using: &generator)
                let start = base.addingTimeInterval(Double(day) * 86_400 + jitter)
                let id = "\(day)"
                cycles.append(cycle(id, at: start))
                for _ in 0..<Int.random(in: 0...4, using: &generator) {
                    let offset = Bool.random(using: &generator)
                        ? edgeOffsets.randomElement(using: &generator) ?? 0
                        : Double.random(in: -5400...5400, using: &generator)
                    let sleepID = Bool.random(using: &generator)
                        ? idPool.randomElement(using: &generator) ?? "a"
                        : "s\(sleeps.count)"
                    sleeps.append(sleep(
                        sleepID, at: start.addingTimeInterval(offset),
                        isNap: Int.random(in: 0..<4, using: &generator) == 0,
                        marker: Double(sleeps.count)
                    ))
                }
                switch Int.random(in: 0..<4, using: &generator) {
                case 0: break
                case 1: recoveries[CycleID(id)] = recovery(cycle: id, sleep: "ghost")
                default:
                    if let target = sleeps.randomElement(using: &generator) {
                        recoveries[CycleID(id)] = recovery(cycle: id, sleep: target.sleepID.rawValue)
                    }
                }
            }
            sleeps.shuffle(using: &generator)
            totalChecked += cycles.count * 2
            totalDisagreements += disagreements(cycles: cycles, sleeps: sleeps, recoveries: recoveries)
        }
        #expect(totalChecked > 4_000)
        #expect(totalDisagreements == 0)
    }

    @Test("建行与配对不一致检查：用索引的结果与逐周期调 DayBoundary.mainSleep 的参考实现逐项相等")
    func rowsAndMismatchesMatchReference() throws {
        var generator = SeededGenerator(seed: 17)
        for _ in 0..<50 {
            var set = EngineFixtures.consecutiveDays(20)
            // 打乱配对：一些 recovery 指向别的夜或悬空，一些主睡眠挪到容差边界外，加几条小睡。
            for day in 0..<20 {
                let id = CycleID("\(day + 1)")
                switch Int.random(in: 0..<5, using: &generator) {
                case 0: set.recoveries[id] = EngineFixtures.recovery(day: day, sleepID: "ghost")
                case 1: set.recoveries[id] = EngineFixtures.recovery(day: day, sleepID: "s\(Int.random(in: 1...20, using: &generator))")
                case 2: set.recoveries[id] = nil
                default: break
                }
                if Int.random(in: 0..<6, using: &generator) == 0 {
                    set.sleeps[day] = EngineFixtures.sleep(day: day, onsetHour: 23.5 + Double.random(in: -0.01...0.01, using: &generator))
                }
                if Bool.random(using: &generator) {
                    set.sleeps.append(EngineFixtures.sleep(day: day, onsetHour: 23, durationHours: 0.5, isNap: true, id: "nap\(day)"))
                }
            }
            set.sleeps.shuffle(using: &generator)

            let rows = FeatureRowBuilder.rows(
                cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, appleDailies: [:], labels: [:]
            )
            let reference = FeatureRowBuilder.sortedByStart(set.cycles).map { cycle in
                let recovery = set.recoveries[cycle.cycleID]
                return FeatureRow(
                    cycle: cycle, mainSleep: DayBoundary.mainSleep(for: cycle, recovery: recovery, in: set.sleeps),
                    recovery: recovery, labels: []
                )
            }
            // isWorkday 是建行按日历填的（阶段 4 Task 3），与主睡眠配对无关；参考实现只管配对，比较前去掉它。
            #expect(rows.allSatisfy { $0.isWorkday != nil })
            #expect(rows.map { $0.withWorkday(nil) } == reference)

            let mismatches = FeatureRowBuilder.pairingMismatches(
                cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries
            )
            let referenceMismatches: [SleepPairingMismatch] = FeatureRowBuilder.sortedByStart(set.cycles).compactMap { cycle in
                guard let recovery = set.recoveries[cycle.cycleID],
                      let main = DayBoundary.mainSleep(for: cycle, recovery: recovery, in: set.sleeps),
                      main.sleepID != recovery.sleepID else { return nil }
                return SleepPairingMismatch(cycleID: cycle.cycleID, recoverySleepID: recovery.sleepID, mainSleepID: main.sleepID)
            }
            #expect(mismatches == referenceMismatches)
        }
    }
}
