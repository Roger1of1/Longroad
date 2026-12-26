import AppPresentation
import Foundation
import Insights
import SceneEngine
import SwiftUI
import VitalsCore

/// 打开哪一个详情页（`sheet(item:)` 的项；`HomeLayout.Entry` 是 AppPresentation 的类型，不在这里给它补 `Identifiable`）。
struct HomeDetailRoute: Identifiable, Equatable {
    let page: HomeLayout.Entry

    var id: String { page.rawValue }
}

/// 首页读数的详情页（D-UI-8；计划第 4 节「一个弹层，四页按条目换」；since 25 December 2026 each page answers first, `PageBlocks.swift`,
/// under Home's picture close up, D-UI-28）：系统弹层里一张新的纸（`PageFrame`, or `DetailSheetFrame` where a page has no picture），关闭键
/// `detail.close`，整个弹层 `detail.sheet`，每页的正文 `detail.<page>`。读数与首页同源（`HomeReadouts.make`，每分钟按时刻重取），
/// 打开时读一次这一页的序列（`HomeReadoutsModel.loadDetail`），页开着时「Last night」指的那份报告换了（新的一夜落下、重结算）再读一次
///（`DetailLoadKey`）。
///
/// - 首跑（还没有已结算的快照）：这一页自己的读数还在等时换成首跑页（第一幅山坡什么时候来、回填细线、「What to expect」）——
///   坡度首跑时一定在等；天气看画的那张未结算快照（今晨有主睡眠时照样有预报，T36），有数就开它正常的页，与首页条目一致
///  （`HomeLayout.opensFirstRunPage`）。Body age gives way to the first-run page only while nothing has been read yet: once it
///   has a number, or knows what it waits for, its own page says so.
struct HomeDetailSheet: View {
    let page: HomeLayout.Entry
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel
    /// 时钟（与首页同一个，`AppEnvironment.now`）。
    let now: @Sendable () -> Date
    /// The moment the page stands at instead of the clock's (the example: one moment of a day, as its Home); nil on Home.
    var fixedTime: Date? = nil
    /// Home's check-in, for the page that asks "How do you feel?" (Energy on a morning without a forecast); nil where Home has no such
    /// button, and in the example and on a sample day, whose person has nobody to answer for them.
    var checkIn: (() -> CheckInOpening)? = nil
    let onClose: () -> Void

    @State private var openedCheckIn: CheckInOpening?
    @Environment(\.calendar) private var calendar

    var body: some View {
        TimelineView(.everyMinute) { context in
            let chrome: SceneChromeState = scene.chrome
            content(readoutValues(at: AppClock.shown(context.date), under: chrome), under: chrome)
        }
        .environment(\.notebookLiningFigures, true)
        .presentationDetents([.large])
        .task(id: detailLoadKey) {
            await readouts.loadDetail(page)
        }
        // From here and not from the page: it stays while the page under it goes over to a night that has just come in. The mark "not feeling
        // well" may have been set in it, or taken back: the page says so as it closes.
        .sheet(item: $openedCheckIn, onDismiss: { Task { await readouts.loadUnwellMark() } }) { opened in
            CheckInSheet(port: opened.port, exposure: opened.exposure)
        }
    }

    private var openCheckIn: (() -> Void)? {
        guard let checkIn else { return nil }
        return { openedCheckIn = checkIn() }
    }

    /// 读序列的键：这一页，加上「Last night」此刻指的那份报告（`todayReport` 读的是被观察的报告与画面，报告落下时这里重算）。
    private var detailLoadKey: DetailLoadKey {
        let report: DailyReport? = readouts.todayReport(drawn: scene.drawnSnapshot)
        return DetailLoadKey(page: page, cycle: report?.cycleID, generatedAt: report?.generatedAt)
    }

    /// 此刻的读数。时刻表的 `context.date` 是这一分钟的起点，打开弹层或读完序列重画时可能落后近一分钟，所以与首页
    /// `homeFrame(at:)` 一样取它与时钟里较晚的那个：同一个读数在首页与详情页不差一分钟，换天气的那一分钟也不各说各的。
    /// The slope page adds its 28-night series to the slope readout (the band while the report's is not filled in, SDNN nights).
    private func readoutValues(at scheduled: Date, under chrome: SceneChromeState) -> HomeReadouts {
        let date: Date = fixedTime ?? max(scheduled, now())
        let slopeSeries: MetricSeries? = page == .slope ? readouts.series(.hrv) : nil
        return HomeReadouts.make(
            scene: scene, chrome: chrome, readouts: readouts, calendar: calendar, at: date, slopeSeries: slopeSeries
        )
    }

    private var close: NotebookCloseAction {
        NotebookCloseAction(identifier: AccessibilityID.Detail.close, action: onClose)
    }

    @ViewBuilder
    private func content(_ values: HomeReadouts, under chrome: SceneChromeState) -> some View {
        if HomeLayout.opensFirstRunPage(
            page, firstRun: values.firstRun, slope: values.slope, weather: values.weather, bodyAge: values.bodyAge
        ) {
            // The builds that draw the scene Home say what a first picture takes in three sentences (D-UI-25).
            if SceneHome.isChosen {
                FirstRunNeedsPage(checkHealth: nil, close: close)
            } else {
                FirstRunDetailPage(
                    page: page, backfillFill: scene.backfillFill(under: chrome), firstPicture: scene.firstPicture, model: readouts, close: close
                )
            }
        } else {
            let drawn: SceneSnapshot? = scene.drawnSnapshot(under: chrome)
            // The picture over the page stands at the moment its readings do.
            let top = PageTop(scene: scene, date: values.now, isSample: fixedTime != nil)
            switch page {
            case .slope:
                SlopeDetailPage(readouts: values, model: readouts, drawn: drawn, scene: scene, top: top, close: close)
            case .weather, .energy:
                // One page for the forecast and the state now; each entry keeps its own identifier and data sources.
                EnergyDetailPage(
                    entry: page, readouts: values, model: readouts, drawn: drawn, top: top, openCheckIn: openCheckIn, close: close
                )
            case .bodyAge:
                BodyAgeDetailPage(readouts: values, model: readouts, close: close)
            case .road:
                RoadDetailPage(readouts: values, model: readouts, scene: scene, top: top, close: close)
            case .figureAge:
                FigureAgeDetailPage(readouts: values, model: readouts, drawn: drawn, scene: scene, top: top, close: close)
            }
        }
    }
}

/// 详情页什么时候读序列：换页，或「Last night」指的那份报告换了——页开着时新的一夜落下（坡度等着昨晚、手表这时同步上来）、
/// 同一周期 PENDING 换成正式结算（周期不变、`generatedAt` 变）。重读时坡度按新的报告重算 28 夜的窗（`TodayReport.lastNightAnchor`），
/// 睡眠心率、天气与今天的路的入睡钟点也换成含那一夜的序列；只按页读的话这些停在打开时。
private struct DetailLoadKey: Equatable {
    let page: HomeLayout.Entry
    let cycle: CycleID?
    let generatedAt: Date?
}
