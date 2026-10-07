import Foundation
import Testing
@testable import VitalsCore

/// 换夜间来源的时间线（阶段 7 车道 I，裁定 R-P7-I10；T32 缺口 ②）：整理记录、按段只留生效来源的周期与睡眠、段与段之间接上周期、
/// 硬件更换按来源归段。时间用「距 1970-01-01 00:00 UTC 的小时数」；第 k 夜 WHOOP 23:00 + 24k 入睡，同一夜 Apple 晚 6 分钟。
@Suite("夜间来源时间线")
struct NightSourceTimelineTests {

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private static func whoopStart(_ k: Int) -> Double { 23 + 24 * Double(k) }
    private static func appleStart(_ k: Int) -> Double { 23.1 + 24 * Double(k) }

    /// WHOOP 第 `nights` 夜：首尾相接，最新一条开放（`lastOpen`）或已被下一夜闭合。
    private static func whoopCycles(_ nights: ClosedRange<Int>, lastOpen: Bool = true) -> [CycleRecord] {
        nights.map { k in
            let end: Date? = k == nights.upperBound && lastOpen ? nil : h(whoopStart(k + 1))
            return CycleRecord(
                cycleID: CycleID("whoop-\(k)"), start: h(whoopStart(k)), end: end, timezoneOffset: 0,
                strain: 10, scoreState: .scored, updatedAt: h(whoopStart(k) + 9)
            )
        }
    }

    private static func appleCycles(_ nights: ClosedRange<Int>) -> [CycleRecord] {
        nights.map { k in
            CycleRecord(
                cycleID: AppleNightRecord.cycleID(anchorDay: "night-\(k)"), start: h(appleStart(k)),
                end: k == nights.upperBound ? nil : h(appleStart(k + 1)), timezoneOffset: 0,
                strain: nil, scoreState: .scored, updatedAt: h(appleStart(k) + 9)
            )
        }
    }

    private static func sorted(_ cycles: [CycleRecord]) -> [CycleRecord] {
        cycles.sorted { $0.start < $1.start }
    }

    private static func sleep(_ id: String, start: Double) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: h(start), end: h(start + 8), timezoneOffset: 0, isNap: false, scoreState: .scored,
            totalSleepTime: 7 * 3600, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil, sleepNeeded: nil,
            updatedAt: h(start + 9)
        )
    }

    /// WHOOP 第 0–4 夜之后换到 Apple：生效时刻 = 第 4 夜入睡 + 12 h。
    private static let toApple = NightSourceSwitch(
        at: NightSourceTimeline.switchMoment(latestCycleStart: h(whoopStart(4))), from: .whoop, to: .appleWatch
    )

    @Test("生效时刻 = 旧来源最后一个周期的开始 + 12 h")
    func switchMoment() {
        #expect(NightSourceTimeline.switchMoment(latestCycleStart: Self.h(119)) == Self.h(131))
        #expect(Self.toApple.at == Self.h(131))
    }

    @Test("没换过来源：周期、睡眠原样返回（混着两种也不动），来源为 nil，硬件更换 = 两者之并")
    func emptyTimelineIsIdentity() {
        let timeline = NightSourceTimeline([])
        let cycles = Self.sorted(Self.whoopCycles(0...4) + Self.appleCycles(2...6))
        #expect(timeline.isEmpty && timeline.current == nil && timeline.source(at: Self.h(100)) == nil)
        #expect(timeline.apply(cycles) == cycles)
        let sleeps = [Self.sleep("s-1", start: 22.75), Self.sleep("aw-night-1-main", start: 23.1)]
        #expect(timeline.apply(sleeps) == sleeps)
        #expect(timeline.hardwareChanges(whoop: [Self.h(90), Self.h(10)], appleWatch: [Self.h(50)]) == [Self.h(10), Self.h(50), Self.h(90)])
    }

    @Test("换到 Apple：之前只留 WHOOP、之后只留 Apple；WHOOP 最后一个周期接到第一个 Apple 周期，最新一条仍开放")
    func switchToApple() throws {
        let timeline = NightSourceTimeline([Self.toApple])
        #expect(timeline.current == .appleWatch)
        #expect(timeline.source(at: Self.h(130.9)) == .whoop && timeline.source(at: Self.h(131)) == .appleWatch)
        let applied = timeline.apply(Self.sorted(Self.whoopCycles(0...4) + Self.appleCycles(0...6)))
        #expect(applied.map(\.cycleID.rawValue) == ["whoop-0", "whoop-1", "whoop-2", "whoop-3", "whoop-4", "aw-night-5", "aw-night-6"])
        // 第 4 夜两台设备都记了：仍归 WHOOP（Apple 的那一夜晚 6 分钟入睡，也在生效时刻之前）。
        let lastWhoop = try #require(applied.first { $0.cycleID.rawValue == "whoop-4" })
        #expect(lastWhoop.end == Self.h(Self.appleStart(5)))
        #expect(lastWhoop.strain == 10 && lastWhoop.updatedAt == Self.h(Self.whoopStart(4) + 9))
        #expect(applied.last?.end == nil)
        // 段内不动：WHOOP 第 0–3 夜的 end 与输入相同。
        #expect(applied.prefix(4).map(\.end) == Self.whoopCycles(0...4).prefix(4).map(\.end))
    }

    @Test("换到 Apple、还没有 Apple 的夜：WHOOP 继续同步的周期被滤掉，WHOOP 最后一个周期重新开放")
    func switchedButNoNewNightYet() {
        let timeline = NightSourceTimeline([Self.toApple])
        // WHOOP 还戴着：第 5、6 夜照样同步进库，第 4 夜因此已闭合。
        let applied = timeline.apply(Self.sorted(Self.whoopCycles(0...6) + Self.appleCycles(0...4)))
        #expect(applied.map(\.cycleID.rawValue) == ["whoop-0", "whoop-1", "whoop-2", "whoop-3", "whoop-4"])
        #expect(applied.last?.end == nil)
    }

    @Test("WHOOP → Apple → WHOOP：每段只留各自来源；两处接缝都接上")
    func switchBackToWhoop() {
        let back = NightSourceSwitch(
            at: NightSourceTimeline.switchMoment(latestCycleStart: Self.h(Self.appleStart(6))), from: .appleWatch, to: .whoop
        )
        let timeline = NightSourceTimeline([Self.toApple, back])
        #expect(timeline.starts(of: .appleWatch) == [Self.h(131)] && timeline.starts(of: .whoop) == [back.at])
        let applied = timeline.apply(Self.sorted(Self.whoopCycles(0...8) + Self.appleCycles(0...6)))
        #expect(applied.map(\.cycleID.rawValue) == [
            "whoop-0", "whoop-1", "whoop-2", "whoop-3", "whoop-4", "aw-night-5", "aw-night-6", "whoop-7", "whoop-8",
        ])
        #expect(applied[4].end == Self.h(Self.appleStart(5)))
        #expect(applied[6].end == Self.h(Self.whoopStart(7)))
        #expect(applied.last?.end == nil)
    }

    @Test("睡眠按「入睡 + 30 分」判段：早于周期半小时入睡的主睡眠与自己的周期同侧")
    func sleepsFollowSegments() {
        let timeline = NightSourceTimeline([Self.toApple])
        let sleeps = [
            Self.sleep("s-4", start: Self.whoopStart(4) - 0.25), Self.sleep("aw-night-4-main", start: Self.appleStart(4)),
            Self.sleep("s-5", start: Self.whoopStart(5) - 0.25), Self.sleep("aw-night-5-main", start: Self.appleStart(5)),
            Self.sleep("aw-night-5-nap-1", start: Self.appleStart(5) + 15),
        ]
        #expect(timeline.apply(sleeps).map(\.sleepID.rawValue) == ["s-4", "aw-night-5-main", "aw-night-5-nap-1"])
        // 生效时刻前 20 分钟入睡的 WHOOP 主睡眠：+30 分落在新段，跟着它的周期一起被滤掉。
        let edge = NightSourceTimeline([NightSourceSwitch(at: Self.h(23), from: .whoop, to: .appleWatch)])
        #expect(edge.apply([Self.sleep("s-0", start: 22.67)]).isEmpty)
    }

    @Test("整理：乱序按生效时刻排；同一时刻来回换的合成没换；与生效来源相同、来源没变的记录丢掉")
    func normalisesRecords() {
        let a = NightSourceSwitch(at: Self.h(100), from: .whoop, to: .appleWatch)
        let b = NightSourceSwitch(at: Self.h(200), from: .appleWatch, to: .whoop)
        #expect(NightSourceTimeline([b, a]).switches == [a, b])
        // 同一天换过去又换回来：生效时刻相同（同一个「旧来源最后一夜」）→ 合成一次 whoop → whoop，没了。
        #expect(NightSourceTimeline([a, NightSourceSwitch(at: Self.h(100), from: .appleWatch, to: .whoop)]).isEmpty)
        // 已经是 Apple 了又记一次「换到 Apple」：丢掉。
        #expect(NightSourceTimeline([a, NightSourceSwitch(at: Self.h(150), from: .whoop, to: .appleWatch)]).switches == [a])
        // 来源没变的记录（from == to）丢掉；留下的相邻两次首尾相接。
        let kept = NightSourceTimeline([a, NightSourceSwitch(at: Self.h(150), from: .whoop, to: .whoop), b])
        #expect(kept.switches == [a, b])
        #expect(zip(kept.switches, kept.switches.dropFirst()).allSatisfy { $0.to == $1.from })
        #expect(NightSourceTimeline([NightSourceSwitch(at: Self.h(1), from: .whoop, to: .whoop)]).isEmpty)
    }

    @Test("硬件更换按来源归段：WHOOP 段只留登记的 WHOOP 更换、Apple 段只留检测到的换表，加上换来源的时刻")
    func hardwareChangesBySegment() {
        let timeline = NightSourceTimeline([Self.toApple])
        let changes = timeline.hardwareChanges(whoop: [Self.h(150), Self.h(50)], appleWatch: [Self.h(160), Self.h(60)])
        #expect(changes == [Self.h(50), Self.h(131), Self.h(160)])
    }

    @Test("记录的编码往返")
    func codableRoundTrip() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(Self.toApple)
        #expect(try JSONDecoder().decode(NightSourceSwitch.self, from: data) == Self.toApple)
        #expect(String(decoding: data, as: UTF8.self).contains("\"to\":\"appleWatch\""))
    }
}
