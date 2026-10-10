import AppPresentation
import SwiftUI

/// 打开哪一个详情页（`sheet(item:)` 的项；`HomeLayout.Entry` 是 AppPresentation 的类型，不在这里给它补 `Identifiable`）。
struct HomeDetailRoute: Identifiable, Equatable {
    let page: HomeLayout.Entry

    var id: String { page.rawValue }
}

/// 首页读数的详情页（D-UI-8；计划第 4 节「一个弹层，四页按条目换」）：系统弹层里一张新的纸（`DetailSheetFrame`），关闭键
/// `detail.close`，整个弹层 `detail.sheet`，每页的正文 `detail.<page>`。读数与首页同源（`HomeReadouts.make`，每分钟按时刻重取），
/// 每次打开读一次这一页的序列（`HomeReadoutsModel.loadDetail`）。
///
/// - 首跑（还没有已结算的快照）：坡度、天气、身体年龄三页换成首跑页（第一幅山坡什么时候来、回填细线、「What comes when」）。
/// - 身体年龄的遮挡与首页同一个状态（`bodyAgeRevealed`）：这里点「Show」，回到首页也是显出的；「Hide on Home again」再遮上。
struct HomeDetailSheet: View {
    let page: HomeLayout.Entry
    let scene: SceneScreenModel
    let readouts: HomeReadoutsModel
    @Binding var bodyAgeRevealed: Bool
    let onClose: () -> Void

    @Environment(\.calendar) private var calendar

    var body: some View {
        TimelineView(.everyMinute) { context in
            content(HomeReadouts.make(scene: scene, readouts: readouts, calendar: calendar, at: context.date))
        }
        .presentationDetents([.large])
        .task(id: page) {
            await readouts.loadDetail(page)
        }
    }

    private var close: NotebookCloseAction {
        NotebookCloseAction(identifier: AccessibilityID.Detail.close, action: onClose)
    }

    @ViewBuilder
    private func content(_ values: HomeReadouts) -> some View {
        if values.firstRun && page != .road {
            FirstRunDetailPage(page: page, backfillFill: scene.backfillFill, model: readouts, close: close)
        } else {
            switch page {
            case .slope:
                SlopeDetailPage(readouts: values, model: readouts, drawn: scene.drawnSnapshot, close: close)
            case .weather:
                WeatherDetailPage(readouts: values, model: readouts, drawn: scene.drawnSnapshot, close: close)
            case .bodyAge:
                BodyAgeDetailPage(readouts: values, model: readouts, revealed: $bodyAgeRevealed, close: close)
            case .road:
                RoadDetailPage(readouts: values, model: readouts, drawn: scene.drawnSnapshot, close: close)
            }
        }
    }
}
