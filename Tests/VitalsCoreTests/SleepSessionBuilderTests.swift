import Foundation
import Testing
@testable import VitalsCore

/// Apple Watch 睡眠分期 → 睡眠段 → 主睡眠与小睡（阶段 7 车道 I，裁定 R-P7-I11）。
///
/// 时间用「距 1970-01-01 00:00 UTC 的小时数」构造：`h(23)` = 1970-01-01 23:00 UTC，`h(31)` = 次日 07:00。
@Suite("Apple 睡眠分段与主睡眠")
struct SleepSessionBuilderTests {

    private func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private func sample(
        _ stage: SleepStageSample.Stage, _ start: Double, _ end: Double, offset: TimeInterval = 0
    ) -> SleepStageSample {
        SleepStageSample(stage: stage, start: h(start), end: h(end), timezoneOffset: offset)
    }

    /// 一夜典型的分期：23:00–07:00，中间 03:00–03:30 醒一次。
    private func typicalNight(from start: Double = 23) -> [SleepStageSample] {
        [
            sample(.asleepCore, start, start + 1.5),
            sample(.asleepDeep, start + 1.5, start + 2.5),
            sample(.asleepREM, start + 2.5, start + 4),
            sample(.awake, start + 4, start + 4.5),
            sample(.asleepCore, start + 4.5, start + 7),
            sample(.asleepREM, start + 7, start + 8),
        ]
    }

    @Test("典型的一夜：一段；睡着 7.5 h（清醒不计入）、REM 2.5 h、深睡 1 h、清醒 0.5 h")
    func typicalNightIsOneSession() throws {
        let sessions = SleepSessionBuilder.sessions(from: typicalNight())
        #expect(sessions.count == 1)
        let session = try #require(sessions.first)
        #expect(session.start == h(23))
        #expect(session.end == h(31))
        #expect(session.asleepTime == 7.5 * 3600)
        #expect(session.remTime == 2.5 * 3600)
        #expect(session.deepTime == 3600)
        #expect(session.awakeTime == 1800)
        #expect(session.isStaged)
    }

    @Test("间隙 ≤ 90 分并进同一段，> 90 分另起一段")
    func gapThreshold() {
        let joined = SleepSessionBuilder.sessions(from: [sample(.asleepCore, 23, 26), sample(.asleepCore, 27.5, 30)])
        #expect(joined.count == 1)
        #expect(joined.first?.asleepTime == 5.5 * 3600)
        let split = SleepSessionBuilder.sessions(from: [sample(.asleepCore, 23, 26), sample(.asleepCore, 27.51, 30)])
        #expect(split.count == 2)
    }

    @Test("重叠的样本只算一次；零长、倒置与 inBed 的样本丢弃")
    func overlapsAndJunk() throws {
        let sessions = SleepSessionBuilder.sessions(from: [
            sample(.asleepCore, 23, 26),
            sample(.asleepUnspecified, 25, 27),
            sample(.asleepCore, 28, 28),
            sample(.asleepREM, 29, 28),
            sample(.inBed, 22, 32),
        ])
        let session = try #require(sessions.first)
        #expect(sessions.count == 1)
        #expect(session.start == h(23))
        #expect(session.end == h(27))
        #expect(session.asleepTime == 4 * 3600)
    }

    @Test("只有 asleepUnspecified：没有分期，REM 与深睡为 nil（不是 0）")
    func unstagedSession() throws {
        let session = try #require(SleepSessionBuilder.sessions(from: [sample(.asleepUnspecified, 23, 30)]).first)
        #expect(session.remTime == nil)
        #expect(session.deepTime == nil)
        #expect(!session.isStaged)
        #expect(session.asleepTime == 7 * 3600)
    }

    @Test("段外的 awake 不计入；跨段边界的 awake 只计段内部分")
    func awakeClippedToSession() throws {
        let session = try #require(SleepSessionBuilder.sessions(from: [
            sample(.awake, 22, 23.5),
            sample(.asleepCore, 23, 27),
            sample(.awake, 26.5, 28),
        ]).first)
        #expect(session.awakeTime == 3600)
    }

    @Test("夜锚点日：23:00 入睡归当天，次日 01:00 入睡仍归前一天；按样本时区（东八区）")
    func anchorDay() {
        #expect(SleepSessionBuilder.anchorDay(start: h(23), offset: 0) == "1970-01-01")
        #expect(SleepSessionBuilder.anchorDay(start: h(25), offset: 0) == "1970-01-01")
        #expect(SleepSessionBuilder.anchorDay(start: h(36.5), offset: 0) == "1970-01-02")
        // UTC 15:00 = 东八区 23:00：锚点是东八区的当天。
        #expect(SleepSessionBuilder.anchorDay(start: h(15), offset: 8 * 3600) == "1970-01-01")
        // 1970 年以前补零。
        #expect(SleepSessionBuilder.anchorDay(start: h(-1), offset: 0) == "1969-12-31")
    }

    @Test("每个锚点日取睡着最久且 ≥ 3 h 的段；< 3 h 的夜不出主睡眠（没戴、充电按缺失）")
    func mainSleepSelection() throws {
        let samples = typicalNight(from: 23)                              // 1970-01-01 的夜
            + [sample(.asleepCore, 47, 49.5)]                             // 1970-01-02 只睡了 2.5 h
            + typicalNight(from: 71)                                      // 1970-01-03 的夜
        let nights = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: samples))
        #expect(nights.map(\.anchorDay) == ["1970-01-01", "1970-01-03"])
        #expect(nights.map(\.main.start) == [h(23), h(71)])
    }

    @Test("同一锚点日两段都 ≥ 3 h：长的是主睡眠，短的作为小睡；并列取开始更早的")
    func splitNight() throws {
        let nights = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: [
            sample(.asleepCore, 21, 24.5),                                 // 3.5 h
            sample(.asleepCore, 26.5, 31),                                 // 4.5 h（间隙 2 h）
        ]))
        let night = try #require(nights.first)
        #expect(nights.count == 1)
        #expect(night.main.start == h(26.5))
        #expect(night.naps.isEmpty)                                        // 3.5 h 那段在主睡眠之前：没有周期可归

        let tied = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: [
            sample(.asleepCore, 20, 24), sample(.asleepCore, 26, 30),
        ]))
        #expect(tied.first?.main.start == h(20))
        #expect(tied.first?.naps.map(\.start) == [h(26)])
    }

    @Test("小睡 ≥ 1 h 归到开始在它之前的最近主睡眠；< 1 h 丢弃")
    func napsAttachToPrecedingMain() throws {
        let samples = typicalNight(from: 23)
            + [sample(.asleepCore, 38, 39.25)]                             // 次日 14:00 小睡 75 分
            + [sample(.asleepCore, 42, 42.5)]                              // 次日 18:00 半小时（与上一段隔 2.75 h，自成一段）：丢
            + typicalNight(from: 47)
        let nights = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: samples))
        #expect(nights.count == 2)
        #expect(nights[0].naps.map(\.start) == [h(38)])
        #expect(nights[1].naps.isEmpty)
    }

    @Test("确定性：样本顺序打乱，段与夜逐位相同")
    func orderIndependent() {
        let samples = typicalNight(from: 23) + [sample(.asleepCore, 38, 39.5)] + typicalNight(from: 47)
        let forward = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: samples))
        let reversed = SleepSessionBuilder.nights(from: SleepSessionBuilder.sessions(from: samples.reversed()))
        #expect(forward == reversed)
    }

    @Test("区间并集长度：相接的合并、分离的相加")
    func unionLength() {
        let intervals = [
            DateInterval(start: h(0), end: h(1)), DateInterval(start: h(1), end: h(2)),
            DateInterval(start: h(1.5), end: h(3)), DateInterval(start: h(5), end: h(6)),
        ]
        #expect(SleepSessionBuilder.unionLength(intervals) == 4 * 3600)
        #expect(SleepSessionBuilder.unionLength([]) == 0)
    }
}
