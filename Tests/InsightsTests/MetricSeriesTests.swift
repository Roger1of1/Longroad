import Foundation
import Testing
import VitalsCore
@testable import Insights
@testable import ModelEngine

/// 图表序列（Task 23，第 4.3 节统一样式契约）：日值、7 日线、个人带、离群、来源与代次、不确定度、标注、摘要。
@Suite("MetricSeriesBuilder：每个指标的日值、7 日线、带、离群、标注与摘要")
struct MetricSeriesTests {

    typealias F = SeriesFixtures

    /// ln rMSSD 慢慢起伏的 40 夜。
    static func hrv(_ index: Int) -> Double { 60 * exp(0.12 * sin(Double(index) / 2.5)) }

    // MARK: - 每个指标一条端到端小序列（4 组）

    @Test("端到端 · WHOOP 的夜间指标：每天一个点、样式取目录、单位与值、来源 WHOOP")
    func nightlyMetrics() {
        let inputs = F.inputs(nights: F.nights(40) { i, spec in spec.hrv = Self.hrv(i) })
        let expected: [MetricID: Double] = [
            .sleepingHeartRate: 52, .respiratoryRate: 14.5, .bloodOxygen: 96, .sleepDuration: 7, .bedtime: 23 * 60,
        ]
        for metric in [MetricID.hrv, .sleepingHeartRate, .respiratoryRate, .skinTemperature, .bloodOxygen, .sleepDuration, .bedtime] {
            let series = MetricSeriesBuilder.series(metric, inputs: inputs, days: F.range(30, 39))
            #expect(series.style == MetricStyleCatalog.style(for: metric))
            #expect(series.points.count == 10 && series.points.map(\.day) == (30...39).map(F.day))
            #expect(series.points.allSatisfy { $0.value != nil && $0.source == .whoop }, "\(metric)")
            if let value = expected[metric] { #expect(series.points.allSatisfy { $0.value == value }, "\(metric)") }
        }
        // 皮温是相对 60 日趋势的偏离：常数皮温 → 0。
        let skin = MetricSeriesBuilder.series(.skinTemperature, inputs: inputs, days: F.range(30, 39))
        #expect(skin.points.allSatisfy { $0.value == 0 })
        #expect(skin.style.unit == .degreesCelsiusDelta)
    }

    @Test("只戴 Apple Watch（车道 I T35）：夜间指标的来源记 Apple Watch、换设备看 Apple 的换表日；值与 WHOOP 口径相同；白天与派生指标的来源不变")
    func appleNightSourceRelabelsNightlyMetrics() {
        let whoop = F.inputs(nights: F.nights(40) { i, spec in spec.hrv = Self.hrv(i) }, whoopChanges: [F.day(33)], appleChanges: [F.day(35)])
        let apple = F.inputs(
            nights: F.nights(40) { i, spec in spec.hrv = Self.hrv(i) }, whoopChanges: [F.day(33)], appleChanges: [F.day(35)],
            nightSource: .appleWatch
        )
        for metric in [MetricID.hrv, .sleepingHeartRate, .respiratoryRate, .skinTemperature, .bloodOxygen, .sleepDuration, .bedtime] {
            let whoopSeries = MetricSeriesBuilder.series(metric, inputs: whoop, days: F.range(30, 39))
            let appleSeries = MetricSeriesBuilder.series(metric, inputs: apple, days: F.range(30, 39))
            #expect(appleSeries.style.source == .appleWatch, "\(metric)")
            #expect(appleSeries.points.map { $0.value } == whoopSeries.points.map { $0.value }, "\(metric)")
            #expect(appleSeries.points.allSatisfy { $0.value == nil || $0.source == .appleWatch }, "\(metric)")
            #expect(SeriesAnnotator.deviceChanges(for: metric, inputs: apple) == [F.day(35)], "\(metric)")
            #expect(SeriesAnnotator.deviceChanges(for: metric, inputs: whoop) == [F.day(33)], "\(metric)")
        }
        for metric in [MetricID.steps, .walkingSpeed, .bodyAge, .cardioFitness] {
            #expect(MetricStyleCatalog.style(for: metric, nightSource: .appleWatch) == MetricStyleCatalog.style(for: metric))
        }
        for metric in MetricID.allCases {
            #expect(MetricStyleCatalog.style(for: metric, nightSource: .whoop) == MetricStyleCatalog.style(for: metric))
        }
    }

    @Test("端到端 · Apple 的白天指标：起床日的值、来源 Apple Watch / iPhone、滚动中位 ± IQR 或滞后范围")
    func appleMetrics() {
        let days = (0..<45).map {
            F.appleDay($0, steps: 8_000 + Double($0 % 5) * 100, speed: 1.2 + Double($0 % 3) * 0.05, zeroStep: 60 + Double($0 % 4))
        }
        let inputs = F.inputs(appleDays: days)
        for metric in [MetricID.steps, .activityEquivalents, .walkingSpeed, .walkingHeartRate, .daytimeRestingHeartRate] {
            let series = MetricSeriesBuilder.series(metric, inputs: inputs, days: F.range(30, 44))
            #expect(series.points.allSatisfy { $0.value != nil && $0.source == MetricStyleCatalog.style(for: metric).source }, "\(metric)")
            #expect(series.points.allSatisfy { $0.band != nil }, "\(metric) 的带")
        }
        let steps = MetricSeriesBuilder.series(.steps, inputs: inputs, days: F.range(44, 44)).points[0]
        // 前 28 天：8000、8100、8200、8300、8400 循环 → 中位 8200、Q1 8100、Q3 8300 → 8200 ± 200。
        #expect(steps.band == 8_000...8_400)
        #expect(steps.source == .appleWatch)
        #expect(MetricSeriesBuilder.series(.walkingSpeed, inputs: inputs, days: F.range(44, 44)).points[0].source == .iPhone)
    }

    @Test("端到端 · 稀疏指标：VO2 ± 单样本 SD 的不确定度、60 日均线；心率恢复 28 日均线；没有样本的天没有值")
    func sparseMetrics() {
        let inputs = F.inputs(
            vo2: [SeriesInputs.Sample(day: F.day(0), value: 40), SeriesInputs.Sample(day: F.day(20), value: 42)],
            recovery: [SeriesInputs.Sample(day: F.day(5), value: 25), SeriesInputs.Sample(day: F.day(40), value: 29)]
        )
        let vo2 = MetricSeriesBuilder.series(.cardioFitness, inputs: inputs, days: F.range(0, 30))
        #expect(vo2.points[20].value == 42)
        #expect(abs((vo2.points[20].uncertainty?.lowerBound ?? 0) - 40.8) < 1e-12 && abs((vo2.points[20].uncertainty?.upperBound ?? 0) - 43.2) < 1e-12)
        #expect(vo2.points[21].value == nil && vo2.points[21].rolling7 == 41, "60 日均 = (40 + 42) / 2")
        #expect(vo2.style.directionOnly)
        let hrr = MetricSeriesBuilder.series(.heartRateRecovery, inputs: inputs, days: F.range(0, 40))
        #expect(hrr.points[33].rolling7 == nil, "28 日窗里没有样本")
        #expect(hrr.points[40].rolling7 == 29)
        #expect(hrr.points[32].rolling7 == 25)
    }

    @Test("端到端 · 周值：SRI 近 8 周中位 ± 5、身体年龄持平带 ±4 与 Δ 区间；周值没有 7 日线")
    func weeklyMetrics() {
        let sri = (0..<10).map { SeriesInputs.Weekly(day: F.day($0 * 7), value: 80 + Double($0)) }
        let age = [SeriesInputs.Weekly(day: F.day(63), value: -3, interval: -5.5...(-1.0))]
        let inputs = F.inputs(sri: sri, bodyAge: age)
        let regularity = MetricSeriesBuilder.series(.sleepRegularity, inputs: inputs, days: F.range(56, 63))
        // 第 63 天的周值 89，近 8 个周值 82…89 → 中位 85.5 ± 5。
        #expect(regularity.points.last?.value == 89 && regularity.points.last?.band == 80.5...90.5)
        #expect(regularity.points.allSatisfy { $0.rolling7 == nil })
        let body = MetricSeriesBuilder.series(.bodyAge, inputs: inputs, days: F.range(56, 63))
        #expect(body.points.last?.value == -3 && body.points.last?.band == -4...4 && body.points.last?.uncertainty == -5.5...(-1.0))
        #expect(body.points.last?.source == .derived)
    }

    // MARK: - 规则

    @Test("HRV：value 为 ms、lnValue = ln(value)、刻度对数；7 日线、带、不确定度都在 ln 上")
    func hrvLogScale() {
        let inputs = F.inputs(nights: F.nights(40) { i, spec in
            spec.hrv = Self.hrv(i)
            spec.levelInterval = [.lnRMSSD: 4.0...4.2]
        })
        let series = MetricSeriesBuilder.series(.hrv, inputs: inputs, days: F.range(30, 39))
        #expect(series.style.scale == .logarithmic && series.style.unit == .milliseconds)
        for (offset, point) in series.points.enumerated() {
            let expected = Self.hrv(30 + offset)
            #expect(abs((point.value ?? 0) - expected) < 1e-9)
            #expect(point.lnValueMatchesValue)
            #expect(point.uncertainty == 4.0...4.2)
            let window = (24 + offset...30 + offset).map { log(Self.hrv($0)) }
            #expect(abs((point.rolling7 ?? 0) - window.reduce(0, +) / 7) < 1e-12)
        }
    }

    @Test("SWC 带取引擎同一个函数：建立后第 t 夜 = 前 28 夜有效 ln 均值 ± max(0.5 × SD, 0.06)；带层未激活没有带")
    func swcBand() {
        let nights = F.nights(40) { i, spec in
            spec.hrv = Self.hrv(i)
            spec.swcActive = i >= 28
        }
        let series = MetricSeriesBuilder.series(.hrv, inputs: F.inputs(nights: nights), days: F.range(20, 39))
        #expect(series.points.prefix(8).allSatisfy { $0.band == nil }, "第 20–27 夜带层未激活")
        for t in 28...39 {
            let window = (t - 28..<t).map { log(Self.hrv($0)) }
            let mean = window.reduce(0, +) / 28
            let sd = (window.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / 27).squareRoot()
            let half = max(0.5 * sd, 0.06)
            let band = series.points[t - 20].band
            #expect(abs((band?.lowerBound ?? 0) - (mean - half)) < 1e-12 && abs((band?.upperBound ?? 0) - (mean + half)) < 1e-12, "第 \(t) 夜")
        }
    }

    @Test("HRV（车道 I T38 第二部分）：只有 SDNN 的表的夜画 SDNN、点标 .sdnn、带是下限 0.20 的 SDNN 带；WHOOP 的点不标、编码缺键")
    func sdnnOnlyWatch() throws {
        let nights = F.nights(40) { i, spec in
            spec.hrv = nil
            spec.sdnn = Self.hrv(i)
            spec.swcActive = i >= 28
        }
        let series = MetricSeriesBuilder.series(.hrv, inputs: F.inputs(nights: nights, nightSource: .appleWatch), days: F.range(28, 39))
        for (offset, point) in series.points.enumerated() {
            let t = 28 + offset
            #expect(abs((point.value ?? 0) - Self.hrv(t)) < 1e-9)
            #expect(point.lnValueMatchesValue && point.hrvMeasure == .sdnn)
            let window = (t - 28..<t).map { log(Self.hrv($0)) }
            let mean = window.reduce(0, +) / 28
            let band = try #require(point.band)
            // SD ≈ 0.085 → 0.5 × SD ≈ 0.04，低于 0.20：半宽就是下限。
            #expect(abs(band.lowerBound - (mean - 0.20)) < 1e-12 && abs(band.upperBound - (mean + 0.20)) < 1e-12, "第 \(t) 夜")
        }
        let whoop = MetricSeriesBuilder.series(.hrv, inputs: F.inputs(nights: F.nights(40) { i, spec in spec.hrv = Self.hrv(i) }), days: F.range(28, 39))
        #expect(whoop.points.allSatisfy { $0.hrvMeasure == nil })
        let data = try JSONEncoder().encode(whoop.points[0])
        #expect(!String(decoding: data, as: UTF8.self).contains("hrvMeasure"))
        #expect(try JSONDecoder().decode(SeriesPoint.self, from: JSONEncoder().encode(series.points[0])) == series.points[0])
        // 没有值的点不标。
        let gap = MetricSeriesBuilder.series(
            .hrv, inputs: F.inputs(nights: F.nights(3) { _, spec in spec.hrv = nil; spec.sdnn = nil }, nightSource: .appleWatch), days: F.range(0, 2)
        )
        #expect(gap.points.allSatisfy { $0.value == nil && $0.hrvMeasure == nil })
        // 准备度的「7 日 HRV」同样标 .sdnn（与图表同一条带）；WHOOP 不标。
        var ready = nights
        ready[39] = F.night(39, { var spec = F.NightSpec(); spec.hrv = nil; spec.sdnn = Self.hrv(39); spec.rolling7 = log(60); return spec }())
        let week = try #require(ReadinessInputsBuilder.measured(nights: ready, options: .standard).measured.first { $0.signal == .hrvWeek })
        #expect(week.hrvMeasure == .sdnn)
        var whoopReady = F.nights(40) { i, spec in spec.hrv = Self.hrv(i) }
        whoopReady[39] = F.night(39, { var spec = F.NightSpec(); spec.hrv = Self.hrv(39); spec.rolling7 = log(60); return spec }())
        let whoopWeek = try #require(ReadinessInputsBuilder.measured(nights: whoopReady, options: .standard).measured.first { $0.signal == .hrvWeek })
        #expect(whoopWeek.hrvMeasure == nil)
    }

    @Test("缺失天为 nil、不插值：没有周期的天、未打分的夜都只有日期；7 日线只用有值的")
    func missingIsNil() {
        var nights = F.nights(20) { i, spec in
            spec.rhr = 50 + Double(i % 3)
            spec.scored = i != 12
        }
        nights.removeAll { $0.day == F.day(15) }
        let series = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(10, 19))
        #expect(series.points.count == 10)
        #expect(series.points[2].value == nil && series.points[5].value == nil, "未打分的第 12 夜、没有周期的第 15 天")
        #expect(series.points[5].source == nil && series.points[5].band == nil)
        let window = [13, 14, 16, 17, 18, 19].map { 50 + Double($0 % 3) }
        #expect(series.points[9].rolling7 == window.reduce(0, +) / 6)
    }

    @Test("7-night line across a WHOOP rMSSD -> SDNN-only switch: stops at the hardware change and never averages the two measures")
    func rollingStopsAtSourceSwitch() {
        // 30 WHOOP nights at 60 ms, then SDNN-only Apple nights at 33 ms; night 30 is the hardware change.
        func nights(calibrating: Bool, marked: Bool) -> [SeriesInputs.Night] {
            F.nights(46) { i, spec in
                guard i >= 30 else { return }
                spec.hrv = nil
                spec.sdnn = 33
                spec.hardwareChanged = marked && i == 30
                spec.calibrating = calibrating && i <= 33
            }
        }
        let calibrated = MetricSeriesBuilder.series(
            .hrv, inputs: F.inputs(nights: nights(calibrating: true, marked: true), nightSource: .appleWatch), days: F.range(28, 45)
        )
        #expect(abs((calibrated.points[0].rolling7 ?? 0) - log(60)) < 1e-12, "night 28: WHOOP only")
        #expect((30...35).allSatisfy { calibrated.points[$0 - 28].rolling7 == nil }, "calibration nights 30-33, then fewer than 3 SDNN nights")
        #expect((36...45).allSatisfy { abs((calibrated.points[$0 - 28].rolling7 ?? 0) - log(33)) < 1e-12 })
        let plain = MetricSeriesBuilder.series(
            .hrv, inputs: F.inputs(nights: nights(calibrating: false, marked: true), nightSource: .appleWatch), days: F.range(28, 45)
        )
        #expect(plain.points[2].rolling7 == nil && plain.points[3].rolling7 == nil, "nights 30-31: fewer than 3 SDNN nights")
        #expect((32...45).allSatisfy { abs((plain.points[$0 - 28].rolling7 ?? 0) - log(33)) < 1e-12 })
        // Without the change marker the measure guard alone still keeps the line on one measure.
        let unmarked = MetricSeriesBuilder.series(
            .hrv, inputs: F.inputs(nights: nights(calibrating: false, marked: false), nightSource: .appleWatch), days: F.range(28, 45)
        )
        #expect((32...45).allSatisfy { abs((unmarked.points[$0 - 28].rolling7 ?? 0) - log(33)) < 1e-12 })
        for series in [calibrated, plain, unmarked] {
            #expect(!series.points.contains { $0.rolling7.map { $0 > log(33) + 1e-9 && $0 < log(60) - 1e-9 } ?? false }, "never a mix")
        }
    }

    @Test("7-night line of a non-HRV night metric restarts at a hardware change (same floor as the engine baselines)")
    func rollingFloorsAtHardwareChange() {
        let nights = F.nights(40) { i, spec in
            spec.rhr = i < 30 ? 50 : 60
            spec.hardwareChanged = i == 30
        }
        let series = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(29, 39))
        #expect(series.points[0].rolling7 == 50)
        #expect(series.points[1].rolling7 == nil && series.points[2].rolling7 == nil, "nights 30-31 only")
        #expect(series.points.dropFirst(3).allSatisfy { $0.rolling7 == 60 })
    }

    @Test("7 日线：窗里有效 < 3 → nil；3 个 → 有")
    func rollingNeedsThree() {
        let nights = F.nights(20) { i, spec in spec.rhr = (i == 13 || i == 16 || i == 19) ? 52 : nil }
        let series = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(17, 19))
        #expect(series.points[1].rolling7 == nil, "第 12–18 夜只有 13、16 两夜")
        #expect(series.points[2].rolling7 == 52, "第 13–19 夜有 13、16、19 三夜")
    }

    @Test("An R1 night (Insights 1.4.0): out of the 7-night line ending on it, as the engine's 7-night mean; counted by later lines and not marked once the engine lets it go; a confirmed one (the row carries the relabel) stays out and is marked")
    func r1NightCountsAgainFromTheNextDay() {
        // Night 7: R1, let go (the row has no EXOGENOUS); night 10: R1, confirmed (the row carries the relabel EXOGENOUS).
        let nights = F.nights(13) { i, spec in
            switch i {
            case 7: spec.rhr = 71; spec.acute = .exogenousSingleNight
            case 10: spec.rhr = 71; spec.acute = .exogenousSingleNight; spec.labels = [.exogenous]
            default: spec.rhr = 50
            }
        }
        let points = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(7, 12)).points
        #expect(points.map(\.rolling7) == [50, 53, 53, 53.5, 53.5, 53.5], "7 out on its day, in from 8; 10 out on its day and after")
        #expect(points.map(\.excludedFromBaseline) == [false, false, false, true, false, false])
        #expect(points.map(\.outlier) == [nil, nil, nil, .excludedLabel, nil, nil])
        // The rule only concerns a metric whose baseline leaves EXOGENOUS out: bedtimes ignore it.
        let bedtimes = MetricSeriesBuilder.series(.bedtime, inputs: F.inputs(nights: nights), days: F.range(7, 7)).points
        #expect(bedtimes[0].rolling7 != nil && bedtimes[0].excludedFromBaseline == false)
    }

    @Test("离群三种原因：基线排除标签（优先、并且排出基线）、|标准化新息| = 3、|基线 z| ≥ 3；2.9 不算")
    func outliers() {
        let nights = F.nights(10) { i, spec in
            switch i {
            case 5: spec.labels = [.travel]; spec.innovation = [.sleepRHR: 3]
            case 6: spec.innovation = [.sleepRHR: -3]
            case 7: spec.baselineZ = [.sleepRHR: 3.4]
            case 8: spec.baselineZ = [.sleepRHR: -2.9]
            case 9: spec.calibrating = true
            default: break
            }
        }
        let points = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(5, 9)).points
        #expect(points.map(\.outlier) == [.excludedLabel, .extremeInnovation, .baselineZ, nil, nil])
        #expect(points.map(\.excludedFromBaseline) == [true, false, false, false, true], "WHOOP 校准夜也排出基线")
        #expect(points.allSatisfy { $0.value != nil }, "只标不删")
    }

    @Test("VO2 高温剔除的点标 heatExcluded、值照给（标出不画）、不进平滑线；步行心率的高温日同样")
    func heatExcluded() {
        let inputs = F.inputs(
            appleDays: (0..<12).map { F.appleDay($0, hot: $0 == 11) },
            vo2: [SeriesInputs.Sample(day: F.day(0), value: 40), SeriesInputs.Sample(day: F.day(10), value: 50, excluded: .heatExcluded)]
        )
        let vo2 = MetricSeriesBuilder.series(.cardioFitness, inputs: inputs, days: F.range(10, 10)).points[0]
        #expect(vo2.value == 50 && vo2.outlier == .heatExcluded && vo2.rolling7 == 40)
        let walking = MetricSeriesBuilder.series(.walkingHeartRate, inputs: inputs, days: F.range(11, 11)).points[0]
        #expect(walking.outlier == .heatExcluded && walking.rolling7 == 100)
    }

    @Test("标注：出行段、身体不适段、换设备日（只标这个指标的来源那一侧）、公共假日、修订日；点带上覆盖它的标注 id")
    func annotations() {
        let nights = F.nights(20) { i, spec in if (3...5).contains(i) { spec.labels = [.travel] } }
        let inputs = F.inputs(
            nights: nights, appleDays: (0..<20).map { F.appleDay($0) }, whoopChanges: [F.day(12)], appleChanges: [F.day(14)],
            holidays: [F.day(1)], revisions: [F.day(7)], userTagged: [F.day(8)...F.day(9)]
        )
        let hrv = MetricSeriesBuilder.series(.hrv, inputs: inputs, days: F.range(0, 19))
        #expect(hrv.annotations.map(\.kind) == [.holiday, .travel, .engineRevision, .feelingUnwell, .deviceChange])
        #expect(hrv.annotations.first { $0.kind == .travel }?.days == F.day(3)...F.day(5))
        #expect(hrv.annotations.first { $0.kind == .feelingUnwell }?.days == F.day(8)...F.day(9))
        #expect(hrv.annotations.allSatisfy { $0.detailKey == "series.annotation." + $0.kind.rawValue })
        #expect(hrv.points[4].annotationIDs == ["travel-\(F.day(3).dayNumber)"])
        #expect(hrv.points[8].outlier == .userTagged && hrv.points[8].excludedFromBaseline)
        let steps = MetricSeriesBuilder.series(.steps, inputs: inputs, days: F.range(0, 19))
        #expect(steps.annotations.filter { $0.kind == .deviceChange }.map(\.days.lowerBound) == [F.day(14)])
    }

    @Test("The day the present body-age formula begins is marked on the body-age series alone, and only inside the window")
    func formulaChange() {
        let weeks = [SeriesInputs.Weekly(day: F.day(6), value: -3), SeriesInputs.Weekly(day: F.day(13), value: -3)]
        let inputs = F.inputs(nights: F.nights(20), bodyAge: weeks, bodyAgeFormulaStart: F.day(6))
        let bodyAge = MetricSeriesBuilder.series(.bodyAge, inputs: inputs, days: F.range(0, 19))
        #expect(bodyAge.annotations.map(\.kind) == [.formulaChange] && bodyAge.annotations.first?.days == F.day(6)...F.day(6))
        #expect(MetricSeriesBuilder.series(.hrv, inputs: inputs, days: F.range(0, 19)).annotations.isEmpty)
        #expect(MetricSeriesBuilder.series(.bodyAge, inputs: inputs, days: F.range(7, 19)).annotations.isEmpty)
        let sameFormula = F.inputs(nights: F.nights(20), bodyAge: weeks)
        #expect(MetricSeriesBuilder.series(.bodyAge, inputs: sameFormula, days: F.range(0, 19)).annotations.isEmpty)
    }

    @Test("来源与设备代次：有值的点记来源；代次 = 这一天及之前这个来源的换设备次数")
    func deviceEpoch() {
        let inputs = F.inputs(nights: F.nights(15), whoopChanges: [F.day(5), F.day(10)])
        let points = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: inputs, days: F.range(0, 14)).points
        #expect(points[4].deviceEpoch == 0 && points[5].deviceEpoch == 1 && points[9].deviceEpoch == 1 && points[10].deviceEpoch == 2)
        #expect(points.allSatisfy { $0.source == .whoop })
    }

    @Test("入睡的 7 日环形均值跨午夜：23:30 与 00:30 交替 → 午夜附近（4 个 00:30、3 个 23:30 → 00:04），不是 12:00")
    func bedtimeCircular() {
        let nights = F.nights(10) { i, spec in spec.bedtimeHour = i.isMultiple(of: 2) ? 23.5 : 24.5 }
        let point = MetricSeriesBuilder.series(.bedtime, inputs: F.inputs(nights: nights), days: F.range(9, 9)).points[0]
        let rolling = point.rolling7 ?? 720
        // atan(sin 7.5° / (7 cos 7.5°)) = 1.0776° → 4.31 分。
        #expect(abs(rolling - 4.31) < 0.01)
        #expect(point.value == 30)
        #expect(BandCalculator.circularMedian([1_410, 30, 1_410, 30, 1_420]) == 1_420)
    }

    @Test("Clock minutes wrap into [0, 1440) (Insights 1.3.0): a tiny negative remainder gives 0, not 1440; bedtimes on both sides of midnight average to about 0")
    func clockMinutesWrapBelow1440() {
        // −1e-14 + 1440 rounds to 1440 itself (the spacing of doubles near 1440 is about 2.3e-13).
        #expect(-1e-14 + BandCalculator.minutesPerDay == BandCalculator.minutesPerDay)
        #expect(BandCalculator.wrap(-1e-14) == 0)
        #expect(BandCalculator.wrap(-1e-10) == 1_440 - 1e-10)
        #expect(BandCalculator.wrap(-0.5) == 1_439.5 && BandCalculator.wrap(1_440) == 0 && BandCalculator.wrap(2_880.25) == 0.25)
        #expect(BandCalculator.wrap(0) == 0 && BandCalculator.wrap(1_439.75) == 1_439.75)
        // 23:50 and 00:10: the resultant angle is a rounding error either side of 0 (the 1.2.0 mean was 1440 on Linux).
        for minutes in [[1_430.0, 10], [1_435.5, 4.5], [1_420.3, 19.7], [1_410, 30, 1_410, 30]] {
            let mean = BandCalculator.circularMean(minutes) ?? -1
            let median = BandCalculator.circularMedian(minutes) ?? -1
            for value in [mean, median] {
                #expect(value >= 0 && value < 1_440, "\(minutes)")
                #expect(min(value, 1_440 - value) < 1e-9, "\(minutes)")
            }
        }
    }

    // MARK: - 摘要

    @Test("摘要：|差| 在噪声内 → notEnoughChangeToCall；清楚的变化 → higher")
    func summaryNoise() {
        let noisy = F.nights(35) { i, spec in spec.rhr = (i.isMultiple(of: 2) ? 48 : 58) + (i >= 28 ? 1 : 0) }
        let quiet = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: noisy), days: F.range(0, 34)).summary
        #expect(quiet.verdict == .notEnoughChangeToCall)
        #expect(quiet.validDays == 35 && quiet.coverage == 1)
        let clear = F.nights(35) { i, spec in spec.rhr = (i >= 28 ? 60 : 52) + Double(i % 2) * 0.5 }
        let summary = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: clear), days: F.range(0, 34)).summary
        #expect(summary.verdict == .higher && (summary.change ?? 0) > 7.5)
    }

    @Test("摘要：最近一周有效 3 天 → insufficientData；覆盖率 = 有值天数 / 窗长")
    func summaryInsufficient() {
        let nights = F.nights(35) { i, spec in spec.rhr = (i >= 28 && i % 2 == 0) ? nil : 52 }
        let summary = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(0, 34)).summary
        #expect(summary.verdict == .insufficientData && summary.change == nil)
        #expect(summary.validDays == 31 && abs(summary.coverage - 31.0 / 35) < 1e-12)
    }

    @Test("摘要：窗内换设备 → 只用更换后的点（旧设备偏高 18 bpm 也不会说「更低」）")
    func summarySameDevice() {
        let nights = F.nights(35) { i, spec in spec.rhr = i < 20 ? 70 : 52 + Double(i % 2) }
        let withChange = MetricSeriesBuilder.series(
            .sleepingHeartRate, inputs: F.inputs(nights: nights, whoopChanges: [F.day(20)]), days: F.range(0, 34)
        ).summary
        #expect(withChange.verdict == .notEnoughChangeToCall)
        let without = MetricSeriesBuilder.series(.sleepingHeartRate, inputs: F.inputs(nights: nights), days: F.range(0, 34)).summary
        #expect(without.verdict == .lower, "不按设备分段时会被旧设备骗")
        let late = MetricSeriesBuilder.series(
            .sleepingHeartRate, inputs: F.inputs(nights: nights, whoopChanges: [F.day(30)]), days: F.range(0, 34)
        ).summary
        #expect(late.verdict == .insufficientData, "更换落在最近一周：前段没有同一设备的点")
    }

    @Test("HealthKit 读不到：Apple 的指标整段 nil、摘要数据不够、覆盖 0；WHOOP 的指标不受影响")
    func appleUnavailable() {
        let inputs = F.inputs(nights: F.nights(10), appleDays: (0..<10).map { F.appleDay($0) }, appleData: false)
        for metric in [MetricID.steps, .walkingSpeed, .walkingHeartRate, .daytimeRestingHeartRate, .cardioFitness] {
            let series = MetricSeriesBuilder.series(metric, inputs: inputs, days: F.range(0, 9))
            #expect(series.points.allSatisfy { $0.value == nil } && series.summary.verdict == .insufficientData && series.summary.coverage == 0)
        }
        #expect(MetricSeriesBuilder.series(.sleepingHeartRate, inputs: inputs, days: F.range(0, 9)).points.allSatisfy { $0.value != nil })
    }

    // MARK: - 确定性、编码、目录

    @Test("确定性与编码：同一输入两次构建逐位相同（含 CanonicalJSON 字节）；往返相等；样式与目录一致")
    func deterministicAndCodable() throws {
        let inputs = F.inputs(nights: F.nights(40) { i, spec in spec.hrv = Self.hrv(i) }, appleDays: (0..<40).map { F.appleDay($0) })
        for metric in MetricID.allCases {
            let first = MetricSeriesBuilder.series(metric, inputs: inputs, days: F.range(30, 39))
            let second = MetricSeriesBuilder.series(metric, inputs: inputs, days: F.range(30, 39))
            #expect(first == second)
            let data = try CanonicalJSON.encode(first)
            #expect(try CanonicalJSON.encode(second) == data)
            #expect(try CanonicalJSON.decode(MetricSeries.self, from: data) == first)
            #expect(first.style == MetricStyleCatalog.style(for: metric))
        }
    }

    @Test("皮温的 60 日趋势与引擎同一定义（对拍 RobustBaseline 的单窗参考实现，含标签与更换下界）")
    func skinTrendMatchesEngine() {
        let nights = F.nights(90) { i, spec in
            spec.skin = 33 + 0.01 * Double(i) + (i % 7 == 0 ? 0.4 : 0)
            if i % 11 == 0 { spec.labels = [.travel] }
            spec.calibrating = i == 17
            spec.hardwareChanged = i == 70
        }
        let rows = nights.map(\.row)
        for t in rows.indices {
            let engine = RobustBaseline.rollingMedian(
                rows: rows, endingAt: t, overrides: [:],
                floor: rows.indices.last { $0 <= t && $0 >= max(0, t - 108) && rows[$0].hardwareChanged } ?? 0
            )
            #expect(BandCalculator.skinTempTrend(rows: rows, at: t) == engine, "第 \(t) 夜")
        }
    }
}
