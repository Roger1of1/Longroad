import Foundation
import Insights
import VitalsCore

/// 详情页底部的「数据来源」行（D-UI-10 第 9 条，A7；调研地图 map-ports-coverage 第 8d 节）。纯函数，照实写：
///
/// - Energy (LP4 Step C): the same inputs as the weather (its estimate is the sky's forecast); the answers are the app's own.
/// - Today's age (the daily age's phase 2): last night's heart (HRV, sleeping heart rate) and sleep, yesterday's steps.
/// - 每页列它真正用到的输入，来源按统一样式契约（`MetricStyleCatalog.style(for:nightSource:)`）与场景服务读的东西：
///   - 坡度：夜间 HRV、睡眠心率（夜间来源）。不列白天心率（坡度不用它）。
///   - 天气：起床时刻与昨晚的睡眠（夜间来源）；锻炼（Apple Watch，夜间来源是 WHOOP 时 WHOOP 的锻炼也用）；白天心率（Apple Watch）。
///   - 身体年龄：心肺适能（Apple Watch）、睡眠心率与睡眠规律（夜间来源）、步速（**iPhone**）。Until AgeEngine 3.7.0 (2 November 2026)
///     the page also listed blood pressure (cuff readings in the Health app) in a week with readings; body age no longer uses it.
///   - 今天的路：步数（Apple Watch，健康 app 合并了手表与手机）、昨晚的睡眠（夜间来源）。
/// - 只戴 Apple Watch（夜间来源 `.appleWatch`）时整页不出现 WHOOP（R-P6-36）；用到 WHOOP 读数的页写一行「Data by WHOOP」
///  （`showsDataByWhoop`；WHOOP 品牌规范）。同一来源的输入合成一行，行按首次出现的顺序。
public enum DataSourceRows {

    /// 详情页（与首页条目同一组：坡度、天气、身体年龄、今天的路）。
    public typealias Page = HomeLayout.Entry

    /// 一行的来源（链接：WHOOP → WHOOP app，其余 → 健康 app）。
    public enum Source: String, Sendable, Equatable, CaseIterable {
        case whoop
        case appleWatch
        case iPhone
        /// 健康 app 里手记或派生的（`source(of:nightSource:)`；今天这几页上没有这样的输入）。
        case healthApp
    }

    /// 一行里列的输入（视图映射成目录键）。
    public enum Input: String, Sendable, Equatable, CaseIterable {
        case overnightHRV
        case sleepingHeartRate
        case wakeTime
        case lastNightsSleep
        case workouts
        case daytimeHeartRate
        case cardioFitness
        case sleepRegularity
        case walkingSpeed
        case steps
    }

    public struct Row: Sendable, Equatable {
        public let source: Source
        public let inputs: [Input]

        public init(source: Source, inputs: [Input]) {
            self.source = source
            self.inputs = inputs
        }
    }

    public static func rows(for page: Page, nightSource: NightSource) -> [Row] {
        group(inputs(for: page, nightSource: nightSource))
    }

    /// 这一页用到 WHOOP 的读数：写「Data by WHOOP」。
    public static func showsDataByWhoop(for page: Page, nightSource: NightSource) -> Bool {
        rows(for: page, nightSource: nightSource).contains { $0.source == .whoop }
    }

    /// 一页的（来源, 输入）表，按页上的顺序。
    static func inputs(for page: Page, nightSource: NightSource) -> [(Source, Input)] {
        switch page {
        case .slope:
            return [
                (source(of: .hrv, nightSource: nightSource), .overnightHRV),
                (source(of: .sleepingHeartRate, nightSource: nightSource), .sleepingHeartRate),
            ]
        case .weather, .energy:
            // The Energy page's estimate comes from the same forecast as the sky (LP4 Step C); answers are the app's own.
            var list: [(Source, Input)] = [
                (source(of: .bedtime, nightSource: nightSource), .wakeTime),
                (source(of: .sleepDuration, nightSource: nightSource), .lastNightsSleep),
                (.appleWatch, .workouts),
            ]
            if nightSource == .whoop { list.append((.whoop, .workouts)) }
            list.append((.appleWatch, .daytimeHeartRate))
            return list
        case .bodyAge:
            return [
                (source(of: .cardioFitness, nightSource: nightSource), .cardioFitness),
                (source(of: .sleepingHeartRate, nightSource: nightSource), .sleepingHeartRate),
                (source(of: .sleepRegularity, nightSource: nightSource), .sleepRegularity),
                (source(of: .walkingSpeed, nightSource: nightSource), .walkingSpeed),
            ]
        case .road:
            return [
                (source(of: .steps, nightSource: nightSource), .steps),
                (source(of: .sleepDuration, nightSource: nightSource), .lastNightsSleep),
            ]
        case .figureAge:
            // Today's age reads last night's heart and sleep and yesterday's steps (the daily age's rule A).
            return [
                (source(of: .hrv, nightSource: nightSource), .overnightHRV),
                (source(of: .sleepingHeartRate, nightSource: nightSource), .sleepingHeartRate),
                (source(of: .sleepDuration, nightSource: nightSource), .lastNightsSleep),
                (source(of: .steps, nightSource: nightSource), .steps),
            ]
        }
    }

    /// 指标在统一样式契约里的来源设备 → 行的来源（派生与手记的不会出现在这几页上，按健康 app 记）。
    static func source(of metric: MetricID, nightSource: NightSource) -> Source {
        switch MetricStyleCatalog.style(for: metric, nightSource: nightSource).source {
        case .whoop: .whoop
        case .appleWatch: .appleWatch
        case .iPhone: .iPhone
        case .userLogged, .derived: .healthApp
        }
    }

    /// 同一来源合成一行，行按来源首次出现的顺序，行内输入按出现顺序、去重。
    static func group(_ pairs: [(Source, Input)]) -> [Row] {
        var order: [Source] = []
        var inputs: [Source: [Input]] = [:]
        for (source, input) in pairs {
            if inputs[source] == nil { order.append(source) }
            if !(inputs[source] ?? []).contains(input) { inputs[source, default: []].append(input) }
        }
        return order.map { Row(source: $0, inputs: inputs[$0] ?? []) }
    }
}
