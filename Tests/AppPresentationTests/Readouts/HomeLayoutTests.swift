import FocusSession
import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// 首页的条目与主按钮（D-UI-10 第 3、11 条；批评 C18、G1、G2）。
@Suite("Readouts：首页版式 HomeLayout")
struct HomeLayoutTests {

    @Test("Open, idle: six entries (Energy after the weather since LP4 Step C, today's age after it since phase 2; body age last); body age hidden on Home: five; body age off: four, no age")
    func openIdle() {
        let all = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: false)
        #expect(all == HomeLayout.Layout(
            entries: [.slope, .weather, .energy, .figureAge, .road, .bodyAge], cards: [.slope, .weather, .energy, .figureAge, .road, .bodyAge],
            showsValues: true, showsSessionEntry: false, primary: .startFocus, showsCheckIn: true, showsSummary: true, showsNotes: true, parts: [.sky, .hill, .you]
        ))
        #expect(HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: true).entries
            == [.slope, .weather, .energy, .figureAge, .road])
        for hides in [false, true] {
            let optedOut = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: true, hidesAgeLine: hides)
            #expect(optedOut.entries == [.slope, .weather, .energy, .road], "one switch: no age entry while body age is off \(hides)")
            #expect(optedOut.parts == [.sky, .hill], "and a touch on the person opens no page \(hides)")
        }
    }

    @Test("The focus button's minutes are there only where it starts a session: open and idle")
    func focusMinutes() {
        func minutes(_ access: HomeLayout.Access, _ stage: HomeLayout.SessionStage) -> Int? {
            HomeLayout.layout(access: access, stage: stage, bodyAgeOptOut: false, hidesAgeLine: false, focusMinutes: 40).focusMinutes
        }
        #expect(minutes(.open, .idle) == 40)
        for stage in HomeLayout.SessionStage.allCases {
            if stage != .idle {
                #expect(minutes(.open, stage) == nil, "End focus names none: \(stage)")
            }
            #expect(minutes(.locked, stage) == nil && minutes(.pendingEntitlement, stage) == nil, "\(stage)")
        }
        let unread = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: false)
        #expect(unread.primary == .startFocus && unread.focusMinutes == nil, "Start focus")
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
            #expect(layout.showsSummary && layout.showsNotes, "Summary and Notes stay during a session: \(stage)")
            #expect(layout.parts == [.sky, .hill, .you], "the picture opens its pages in a session too: \(stage)")
        }
    }

    @Test("Details keeps every card during a session (25 December 2026): only Home's own Notes get fewer")
    func cardsInASession() {
        for optOut in [false, true] {
            for hides in [false, true] {
                let idle = HomeLayout.layout(access: .open, stage: .idle, bodyAgeOptOut: optOut, hidesAgeLine: hides)
                #expect(idle.cards == idle.entries)
                for stage in HomeLayout.SessionStage.allCases {
                    let layout = HomeLayout.layout(access: .open, stage: stage, bodyAgeOptOut: optOut, hidesAgeLine: hides)
                    #expect(layout.cards == idle.cards, "\(stage), body age off \(optOut), hidden \(hides)")
                }
            }
        }
    }

    @Test("锁定（第 11 条）：没有条目与操作行；进行中的会话照常有会话条目与 End focus（R-P6-9）")
    func lockedShowsOnlyTheSession() {
        #expect(HomeLayout.layout(access: .locked, stage: .idle, bodyAgeOptOut: false, hidesAgeLine: false)
            == HomeLayout.Layout(
                entries: [], cards: [], showsValues: false, showsSessionEntry: false, primary: nil, showsCheckIn: false, showsSummary: false,
                showsNotes: false
            ))
        #expect(HomeLayout.layout(access: .locked, stage: .reading, bodyAgeOptOut: false, hidesAgeLine: false)
            == HomeLayout.Layout(
                entries: [], cards: [], showsValues: false, showsSessionEntry: true, primary: .endFocus, showsCheckIn: false,
                showsSummary: false, showsNotes: false
            ))
    }

    @Test("权益未判定的几秒（R-P6-23）：条目照排但不出数、不出按钮、不出会话条目; no summary and no Notes (D-UI-14)")
    func pendingEntitlement() {
        let layout = HomeLayout.layout(access: .pendingEntitlement, stage: .reading, bodyAgeOptOut: false, hidesAgeLine: true)
        #expect(layout == HomeLayout.Layout(
            entries: [.slope, .weather, .energy, .figureAge, .road], cards: [.slope, .weather, .energy, .figureAge, .road], showsValues: false,
            showsSessionEntry: false, primary: nil, showsCheckIn: false, showsSummary: false, showsNotes: false
        ))
    }

    @Test("会话相 → 段：读、走、运动各自；已结束与没有会话是 idle")
    func stages() {
        let segment = Segment(kind: .reading, start: Date(timeIntervalSince1970: 0), end: Date(timeIntervalSince1970: 600))
        #expect(HomeLayout.stage(of: .reading(segment: segment, index: 0)) == .reading)
        #expect(HomeLayout.stage(of: .walking(segment: segment, index: 1)) == .walking)
        #expect(HomeLayout.stage(of: .exercising(since: Date(timeIntervalSince1970: 0))) == .exercising)
        #expect(HomeLayout.stage(of: .ended(reason: .user)) == .idle)
        #expect(HomeLayout.stage(of: nil) == .idle)
    }

    /// Body age since 25 December 2026 (D-UI-25): its own page says what it waits for, so the first-run page stands in for it only
    /// while nothing is read yet (before, until there was a number).
    @Test("首跑的详情页（A11，批评 C7）：只有这一页的读数还在等才是首跑页；未结算快照有预报、身体年龄有话可说就开正常的页；今天的路与不在首跑从不换")
    func firstRunPageOnlyWhileItsReadoutWaits() {
        let reading = SlopeReadout.State.reading(
            SlopeReadout(tier: .steady, milliseconds: 46, usualRange: 41...55, bandWord: nil, isSDNN: false)
        )
        let forecast = WeatherReadout.make(snapshot: ReadoutFixtures.snapshot(), at: ReadoutFixtures.now)
        let emptySky = WeatherReadout.make(snapshot: ReadoutFixtures.snapshot(sketch: [.emptySky]), at: ReadoutFixtures.now)
        #expect(forecast != .waiting && emptySky == .waiting, "前提：有天气的快照出预报，空天不出")
        let early = BodyAgeFigures.state(
            summary: nil, latestEstimate: ReadoutFixtures.estimate(delta: -2.6, lower: -6.1, upper: 0.4, displayed: nil), actualAge: 40
        )
        let released = BodyAgeFigures.state(
            summary: nil, latestEstimate: ReadoutFixtures.estimate(delta: -6.2, lower: -8.4, upper: -4.1, displayed: -6), actualAge: 50
        )

        func opens(
            _ entry: HomeLayout.Entry, firstRun: Bool = true, slope: SlopeReadout.State = .waiting(.firstData),
            weather: WeatherReadout.State = .waiting, bodyAge: BodyAgeFigures.State = .waiting(.notRead)
        ) -> Bool {
            HomeLayout.opensFirstRunPage(entry, firstRun: firstRun, slope: slope, weather: weather, bodyAge: bodyAge)
        }

        // 首跑、样样都在等：坡度、天气、身体年龄是首跑页，今天的路用它自己的页。
        #expect(opens(.slope) && opens(.weather) && opens(.bodyAge))
        #expect(!opens(.road))
        #expect(!opens(.bodyAge, bodyAge: .waiting(.nights)) && !opens(.bodyAge, bodyAge: .waiting(.cardioFitness)), "its page says what it takes")
        // 首跑的早上：未结算快照里有预报（T36）→ 天气页；周更已有早期估计或正式值 → 身体年龄页；坡度照样是首跑页。
        #expect(!opens(.weather, weather: forecast))
        #expect(!opens(.bodyAge, bodyAge: early) && !opens(.bodyAge, bodyAge: released))
        #expect(opens(.slope, weather: forecast, bodyAge: early))
        #expect(!opens(.slope, slope: reading), "坡度有读数就开坡度页")
        // 不在首跑：一律开正常的页（各页自己说在等什么）。
        for entry in HomeLayout.Entry.allCases {
            #expect(!opens(entry, firstRun: false), "\(entry)")
        }
    }
}
