import Foundation
import Testing
import VitalsCore
@testable import Ingestion

/// 有限历史（iOS 27，裁定 R-P7-I17）的纯函数部分：日聚合目标按界挑、界往前放了没有、进度行的新键与「修订还没做完」的判定。
/// 只用纯逻辑文件里的符号，Linux 自查也跑。
@Suite("回填：有限历史的目标挑选与进度（R-P7-I17）")
struct BackfillAuthorizedHistoryPlannerTests {

    private static func day(_ value: Double) -> Date { Date(timeIntervalSince1970: value * 86_400) }

    /// 第 d 个目标：周期号 "c<d>"，窗 [第 d 天 07:00, 第 d 天 23:00)。故意不按顺序给，验证留下的顺序不变。
    private static let targets: [(cycleID: CycleID, window: Range<Date>)] = [3, 1, 2, 5, 4].map { index in
        (CycleID("c\(index)"), day(Double(index) + 7 / 24)..<day(Double(index) + 23 / 24))
    }

    @Test("没有界（完整历史）：目标原样返回，跳过 0")
    func noLimitKeepsEverything() {
        let result = BackfillPlanner.authorizedTargets(Self.targets, since: nil)
        #expect(result.targets.map(\.cycleID) == Self.targets.map(\.cycleID))
        #expect(result.skipped == 0)
    }

    @Test("有界：只留窗起点不早于界的（正好落在界上的留下），顺序不变，数清跳过的")
    func keepsWindowsStartingAtOrAfterTheLimit() {
        // 界 = 第 3 天 07:00：c3 的窗起点正好在界上，留；c1、c2 在界之前，跳过。
        let result = BackfillPlanner.authorizedTargets(Self.targets, since: Self.day(3 + 7 / 24))
        #expect(result.targets.map(\.cycleID) == [CycleID("c3"), CycleID("c5"), CycleID("c4")])
        #expect(result.skipped == 2)
        // 窗跨着界（起点在界前、终点在界后）也跳过：那一天读到的只是后半截。
        let straddling = BackfillPlanner.authorizedTargets(Self.targets, since: Self.day(3 + 12 / 24))
        #expect(straddling.targets.map(\.cycleID) == [CycleID("c5"), CycleID("c4")])
        #expect(straddling.skipped == 3)
        // 界晚于全部窗：全跳过。
        #expect(BackfillPlanner.authorizedTargets(Self.targets, since: Self.day(10)).targets.isEmpty)
        #expect(BackfillPlanner.authorizedTargets([], since: Self.day(1)).skipped == 0)
    }

    @Test("界往前放了：记过界、现在没有了或更早了才算；头一次查到界、界往后收、没变都不算")
    func widenedOnlyWhenAnEarlierOrNoLimitFollowsALimit() {
        let earlier = Self.day(10)
        let later = Self.day(20)
        #expect(BackfillPlanner.authorizedHistoryWidened(from: later, to: nil), "放开成完整历史")
        #expect(BackfillPlanner.authorizedHistoryWidened(from: later, to: earlier), "换成更早的界")
        #expect(!BackfillPlanner.authorizedHistoryWidened(from: earlier, to: later), "界往后收")
        #expect(!BackfillPlanner.authorizedHistoryWidened(from: later, to: later), "没变")
        #expect(!BackfillPlanner.authorizedHistoryWidened(from: nil, to: later), "头一次查到界")
        #expect(!BackfillPlanner.authorizedHistoryWidened(from: nil, to: nil), "一直是完整历史")
    }

    @Test("进度行：这一项加进来之前的行没有新键，解出 nil；有值时原样往返；编码在没有值时不多出键")
    func progressDecodesLegacyRowsAndRoundTrips() throws {
        let window = Self.day(10)..<Self.day(100)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let legacy = BackfillProgress(window: window, startedAt: Self.day(100))
        let legacyJSON = try #require(String(data: try encoder.encode(legacy), encoding: .utf8))
        for key in ["authorizedHistorySince", "dailiesBeforeAuthorizedHistory", "revisionsSkippedBeforeAuthorizedHistory"] {
            #expect(!legacyJSON.contains(key), "没有值时不该编出 \(key)（进度行与之前逐字节相同）")
        }
        let decoded = try JSONDecoder().decode(BackfillProgress.self, from: Data(legacyJSON.utf8))
        #expect(decoded.authorizedHistorySince == nil)
        #expect(decoded.dailiesBeforeAuthorizedHistory == nil)
        #expect(decoded.revisionsSkippedBeforeAuthorizedHistory == nil)

        var limited = legacy
        limited.authorizedHistorySince = Self.day(60)
        limited.dailiesBeforeAuthorizedHistory = 49
        limited.revisionsSkippedBeforeAuthorizedHistory = true
        let roundTripped = try JSONDecoder().decode(BackfillProgress.self, from: try encoder.encode(limited))
        #expect(roundTripped == limited)
    }

    @Test("修订还没做完：四项任一版本不等即是；全等才不是")
    func revisionsPendingChecksAllFourVersions() {
        var progress = BackfillProgress(window: Self.day(10)..<Self.day(100), startedAt: Self.day(100))
        #expect(progress.revisionsPending, "新开的进度四项都没做")
        progress.dailyWindowRevision = BackfillPlanner.dailyWindowRevision
        progress.appleSourceRevision = BackfillPlanner.appleSourceRevision
        progress.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision
        progress.appleFieldsRevision = BackfillPlanner.appleFieldsRevision
        #expect(!progress.revisionsPending)
        for clear in [
            { (p: inout BackfillProgress) in p.dailyWindowRevision = nil },
            { (p: inout BackfillProgress) in p.appleSourceRevision = nil },
            { (p: inout BackfillProgress) in p.restingHeartRateRevision = nil },
            { (p: inout BackfillProgress) in p.appleFieldsRevision = BackfillPlanner.appleFieldsRevision - 1 },
        ] {
            var copy = progress
            clear(&copy)
            #expect(copy.revisionsPending)
        }
    }

    @Test("重开回填带过去的：四项修订的版本与断点、有限历史的界与「修订跳过过界前的行」；别的（阶段、计数、窗口）不带")
    func carryRevisionsCopiesOnlyRevisionAndLimitState() {
        var previous = BackfillProgress(window: Self.day(10)..<Self.day(100), startedAt: Self.day(100))
        previous.phase = .completed
        previous.dailiesIngested = 89
        previous.dailyWindowRevision = 2
        previous.restingHeartRateRevision = 1
        previous.appleSourceRevision = 1
        previous.appleSourceCursor = BackfillDailyCursor(windowStart: Self.day(40), cycleID: CycleID("40"))
        previous.appleFieldsRevision = 3
        previous.appleFieldsCursor = BackfillDailyCursor(windowStart: Self.day(41), cycleID: CycleID("41"))
        previous.authorizedHistorySince = Self.day(60)
        previous.revisionsSkippedBeforeAuthorizedHistory = true

        var reopened = BackfillProgress(window: Self.day(20)..<Self.day(110), startedAt: Self.day(110))
        reopened.carryRevisions(from: previous)
        #expect(reopened.phase == .whoop && reopened.dailiesIngested == 0)
        #expect(reopened.windowStart == Self.day(20) && reopened.windowEnd == Self.day(110))
        #expect(reopened.dailyWindowRevision == 2 && reopened.restingHeartRateRevision == 1)
        #expect(reopened.appleSourceRevision == 1 && reopened.appleSourceCursor == previous.appleSourceCursor)
        #expect(reopened.appleFieldsRevision == 3 && reopened.appleFieldsCursor == previous.appleFieldsCursor)
        #expect(reopened.authorizedHistorySince == Self.day(60))
        #expect(reopened.revisionsSkippedBeforeAuthorizedHistory == true)
    }
}
