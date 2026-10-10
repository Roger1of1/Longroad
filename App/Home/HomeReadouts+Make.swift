import AppCore
import AppPresentation
import Foundation

extension HomeReadouts {
    /// 此刻首页与详情页的读数：从场景屏模型（画的那张快照、有没有已结算的快照、此刻的语义参数）与首页读数模型现取，判定都在
    /// 两个模型与 `Readouts/` 的纯函数里。读数与画面同源（`drawnSnapshot`，锁定与预判锁定时为 nil）。还没读过、或不能出数时
    /// 各条一律按「还没有」给（坡度等第一份数据、天气等预报、今天的路等快照）。
    @MainActor
    static func make(scene: SceneScreenModel, readouts: HomeReadoutsModel, calendar: Calendar, at date: Date) -> HomeReadouts {
        let drawn = scene.drawnSnapshot
        let firstRun: Bool = !scene.hasSettledSnapshot
        let detail = readouts.todayDetail
        let parameters = drawn == nil ? nil : scene.parameters(at: date)
        return HomeReadouts(
            slope: readouts.slope(drawn: drawn, firstRun: firstRun) ?? .waiting(.firstData),
            slopeSince: readouts.slopeSince(drawn: drawn).flatMap { $0.startDate(in: calendar) },
            weather: readouts.weather(drawn: drawn, at: date) ?? .waiting,
            hitRate: readouts.forecastScorecard?.forecast.rate,
            bodyAge: readouts.bodyAge(drawn: drawn),
            road: RoadReadout.make(
                parameters: parameters, stepsNow: detail?.stepsNow, sleptHours: readouts.sleptHours(drawn: drawn), firstRun: firstRun
            ),
            stamp: drawn?.generatedAt,
            firstRun: firstRun,
            now: date
        )
    }
}
