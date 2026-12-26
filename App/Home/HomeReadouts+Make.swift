import AppCore
import AppPresentation
import Foundation
import Insights

extension HomeReadouts {
    /// 此刻首页与详情页的读数：从场景屏模型（画的那张快照、有没有已结算的快照、此刻的语义参数）与首页读数模型现取，判定都在
    /// 两个模型与 `Readouts/` 的纯函数里。读数与画面同源（`drawnSnapshot(under:)`，锁定与预判锁定时为 nil）。不能出数时各条按「在等」给
    ///（坡度等第一份数据、天气等预报、今天的路等快照）；还没读过一次时 `isLoaded` 为假，首页各条按中性的「还没有」画（`HomeBody`）。
    /// `chrome`: the scene model's chrome, resolved once by the caller for everything it draws at this moment.
    /// `slopeSeries`: the slope page's 28-night series, which only that page passes (`HomeReadoutsModel.slope(drawn:firstRun:hrv:)`);
    /// Home passes nil.
    @MainActor
    static func make(
        scene: SceneScreenModel, chrome: SceneChromeState, readouts: HomeReadoutsModel, calendar: Calendar, at date: Date,
        slopeSeries: MetricSeries?
    ) -> HomeReadouts {
        let drawn = scene.drawnSnapshot(under: chrome)
        let firstRun: Bool = !scene.hasSettledSnapshot
        let detail = readouts.todayDetail
        let parameters = drawn == nil ? nil : scene.parameters(at: date, under: chrome)
        return HomeReadouts(
            slope: readouts.slope(drawn: drawn, firstRun: firstRun, hrv: slopeSeries) ?? .waiting(.firstData),
            slopeSince: readouts.slopeSince(drawn: drawn).flatMap { $0.startDate(in: calendar) },
            weather: readouts.weather(drawn: drawn, at: date) ?? .waiting,
            energy: readouts.energy(drawn: drawn, at: date) ?? .waiting,
            figureAge: readouts.figureAge(drawn: drawn) ?? .waiting,
            drawnPerson: parameters.flatMap { $0.sketch.contains(.figureSketch) ? nil : $0.figureAge },
            recoveryPercent: readouts.recoveryPercent(drawn: drawn),
            slept: readouts.sleptHours(drawn: drawn).flatMap(DurationParts.make(hours:)),
            sleep: readouts.sleepAgainstUsual(drawn: drawn),
            action: readouts.action(drawn: drawn),
            advice: parameters?.advice,
            walkIsKeptUp: SceneDayAdvice.keepsUpTheWalk(parameters?.subtitle ?? ""),
            unwellMark: readouts.unwellMark,
            typicalSteps: readouts.typicalSteps,
            actualAge: readouts.actualAge,
            bodyAge: readouts.bodyAge(
                drawn: drawn, isReadingHistory: scene.isReadingHistory, needsProfile: scene.needsProfile
            ) ?? .waiting(.notRead),
            road: RoadReadout.make(
                parameters: parameters, stepsNow: detail?.stepsNow, projection: detail?.stepsProjection, cap: detail?.stepCap
            ),
            stamp: drawn?.generatedAt,
            firstRun: firstRun,
            isLoaded: readouts.isLoaded,
            now: date
        )
    }
}
