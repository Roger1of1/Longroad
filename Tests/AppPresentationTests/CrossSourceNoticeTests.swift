import AppPresentation
import Foundation
import Ingestion
import Testing

/// 跨源不一致提示（阶段 6 裁定 R-P6-14）：只在两表的静息心率差离开常态、提醒被暂停时（`isInconsistent`）出现。
@Suite("跨源不一致提示")
struct CrossSourceNoticeTests {

    private static func status(_ state: CrossSourceRHRState, unusualOffset: Bool = false) -> CrossSourceRHRStatus {
        CrossSourceRHRStatus(latestDate: "2026-10-05", recentDifferences: [3.5, nil, 4.0], state: state, unusualOffset: unusualOffset)
    }

    @Test("跨源提示：isInconsistent → 显示；一致或 nil → 不显示")
    func showsOnlyWhenInconsistent() {
        let shifted = Self.status(.shifted(since: "2026-09-21", offset: 9.5, band: 4.5...14.5, recentMedian: 2.0))
        #expect(shifted.isInconsistent)
        #expect(CrossSourceNotice.shows(shifted))

        #expect(!CrossSourceNotice.shows(nil))
        #expect(!CrossSourceNotice.shows(Self.status(.consistent(offset: 9.5, band: 4.5...14.5))))
        #expect(!CrossSourceNotice.shows(Self.status(.learning(daysWithDifference: 12))))
        #expect(!CrossSourceNotice.shows(Self.status(.relearning(since: "2026-09-01"))))
        // 异常偏移只提示、不抑制：进报告的数据说明，设置页不显示（只管「提醒为什么停了」）。
        #expect(!CrossSourceNotice.shows(Self.status(.consistent(offset: 27, band: 22...32), unusualOffset: true)))
    }
}
