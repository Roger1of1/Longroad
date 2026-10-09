import FocusSession
import Foundation
import Testing
@testable import AppPresentation

/// 首页的条目与主按钮（D-UI-10 第 3、11 条；批评 C18、G1、G2）。
@Suite("Readouts：首页版式 HomeLayout")
struct HomeLayoutTests {

    @Test("放行、空闲：四条，Start focus + How do you feel；首页隐藏年龄行或关闭身体年龄 → 三条")
    func openIdle() {
        let all = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: false)
        #expect(all == HomeLayout.Layout(entries: [.slope, .weather, .bodyAge, .road], showsValues: true, showsSessionEntry: false, primary: .startFocus, showsCheckIn: true))
        for (optOut, hides) in [(true, false), (false, true), (true, true)] {
            let three = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: optOut, hidesAgeLine: hides)
            #expect(three.entries == [.slope, .weather, .road], "\(optOut) \(hides)")
        }
    }

    @Test("会话中（C18）：读书剩天气与今天的路、走动段只剩天气、运动剩天气与今天的路；主按钮原地变 End focus")
    func sessionStages() {
        let cases: [(HomeLayout.SessionStage, [HomeLayout.Entry])] = [
            (.reading, [.weather, .road]), (.walking, [.weather]), (.exercising, [.weather, .road]),
        ]
        for (stage, entries) in cases {
            let layout = HomeLayout.layout(access: .open, stage: stage, bodyAgeOptOut: false, hidesAgeLine: false)
            #expect(layout.entries == entries, "\(stage)")
            #expect(layout.showsSessionEntry && layout.primary == .endFocus && layout.showsCheckIn, "\(stage)")
        }
    }

    @Test("锁定（第 11 条）：没有条目与操作行；进行中的会话照常有会话条目与 End focus（R-P6-9）")
    func lockedShowsOnlyTheSession() {
        #expect(HomeLayout.layout(access: .locked, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: false)
            == HomeLayout.Layout(entries: [], showsValues: false, showsSessionEntry: false, primary: nil, showsCheckIn: false))
        #expect(HomeLayout.layout(access: .locked, stage: .reading, bodyAgeOptOut: false, hidesAgeLine: false)
            == HomeLayout.Layout(entries: [], showsValues: false, showsSessionEntry: true, primary: .endFocus, showsCheckIn: false))
    }

    @Test("权益未判定的几秒（R-P6-23）：条目照排但不出数、不出按钮、不出会话条目")
    func pendingEntitlement() {
        let layout = HomeLayout.layout(access: .pendingEntitlement, stage: .reading, bodyAgeOptOut: false, hidesAgeLine: true)
        #expect(layout == HomeLayout.Layout(entries: [.slope, .weather, .road], showsValues: false, showsSessionEntry: false, primary: nil, showsCheckIn: false))
    }

    @Test("会话相 → 段：读、走、运动各自；已结束与没有会话是 idle；关闭身体年龄时没有身体年龄详情页")
    func stagesAndDetailPages() {
        let segment = Segment(kind: .reading, start: Date(timeIntervalSince1970: 0), end: Date(timeIntervalSince1970: 600))
        #expect(HomeLayout.stage(of: .reading(segment: segment, index: 0)) == .reading)
        #expect(HomeLayout.stage(of: .walking(segment: segment, index: 1)) == .walking)
        #expect(HomeLayout.stage(of: .exercising(since: Date(timeIntervalSince1970: 0))) == .exercising)
        #expect(HomeLayout.stage(of: .ended(reason: .user)) == .idle)
        #expect(HomeLayout.stage(of: nil) == .idle)
        #expect(HomeLayout.detailPages(bodyAgeOptOut: false) == [.slope, .weather, .bodyAge, .road])
        #expect(HomeLayout.detailPages(bodyAgeOptOut: true) == [.slope, .weather, .road])
    }
}
