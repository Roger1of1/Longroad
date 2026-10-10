import Foundation
import SceneEngine
import Testing
@testable import AppPresentation

/// 天气读数：标题「<天气> until <时刻>」/「for the rest of the day」（D-UI-10 第 6 条）、离下一次换天气多久、接下来两段、色条裁窗、天空空白。
@Suite("Readouts：天气 WeatherReadout")
struct WeatherReadoutTests {

    private let now = ReadoutFixtures.now

    private func at(_ hours: Double) -> Date { now.addingTimeInterval(ReadoutFixtures.hours(hours)) }

    private func forecast(_ state: WeatherReadout.State) -> WeatherReadout? {
        if case .forecast(let readout) = state { return readout }
        return nil
    }

    @Test("晴到 4 小时 10 分后转多云：标题 until 那一刻、值是剩下的秒数、接下来两段、色条 8 小时")
    func untilNextTransition() throws {
        let timeline = [
            WeatherTransition(at: at(-3), weather: .clear),
            WeatherTransition(at: at(4 + 10.0 / 60), weather: .cloudy),
            WeatherTransition(at: at(10), weather: .rain),
        ]
        let readout = try #require(forecast(WeatherReadout.make(snapshot: ReadoutFixtures.snapshot(timeline: timeline), at: now)))
        #expect(readout.current == .clear)
        #expect(readout.title == .until(.clear, at(4 + 10.0 / 60)))
        #expect(abs(try #require(readout.remaining) - 15_000) < 1e-6, "4 小时 10 分")
        #expect(readout.next == [
            WeatherReadout.Span(weather: .cloudy, start: at(4 + 10.0 / 60), end: at(10)),
            WeatherReadout.Span(weather: .rain, start: at(10), end: nil),
        ])
        #expect(readout.stripEnd == at(8))
        #expect(readout.strip == [
            WeatherReadout.Span(weather: .clear, start: now, end: at(4 + 10.0 / 60)),
            WeatherReadout.Span(weather: .cloudy, start: at(4 + 10.0 / 60), end: at(8)),
        ])
        #expect(readout.forecastAt == now)
    }

    @Test("之后不再换天气：for the rest of the day，没有剩余时长，色条到预报右端（早于 8 小时时）")
    func noFurtherChange() throws {
        let timeline = [WeatherTransition(at: at(-2), weather: .rain)]
        let readout = try #require(forecast(WeatherReadout.make(
            snapshot: ReadoutFixtures.snapshot(weather: .rain, timeline: timeline), at: now, forecastEnd: at(5)
        )))
        #expect(readout.title == .restOfDay(.rain))
        #expect(readout.remaining == nil && readout.next.isEmpty)
        #expect(readout.stripEnd == at(5))
        #expect(readout.strip == [WeatherReadout.Span(weather: .rain, start: now, end: at(5))])
    }

    @Test("详情页「Rest of today」：stripHours 无穷，色条到预报右端；没有右端时退回 8 小时")
    func detailStripRunsToForecastEnd() throws {
        let timeline = [WeatherTransition(at: at(-1), weather: .clear), WeatherTransition(at: at(2), weather: .cloudy)]
        let snapshot = ReadoutFixtures.snapshot(timeline: timeline)
        let detail = try #require(forecast(WeatherReadout.make(snapshot: snapshot, at: now, forecastEnd: at(12), stripHours: .infinity)))
        #expect(detail.stripEnd == at(12))
        let noEnd = try #require(forecast(WeatherReadout.make(snapshot: snapshot, at: now, forecastEnd: nil, stripHours: .infinity)))
        #expect(noEnd.stripEnd == at(8))
        let pastEnd = try #require(forecast(WeatherReadout.make(snapshot: snapshot, at: now, forecastEnd: at(-1))))
        #expect(pastEnd.stripEnd == at(8), "右端已过：按 8 小时")
    }

    @Test("与前一段相同的转换不算换天气；同一时刻的并列取时刻表里先出现的那条（与画面同一取法）")
    func sameWeatherAndTiesAreHandledLikeThePicture() throws {
        let timeline = [
            WeatherTransition(at: at(-1), weather: .cloudy),
            WeatherTransition(at: at(1), weather: .cloudy),
            WeatherTransition(at: at(2), weather: .rain),
            WeatherTransition(at: at(2), weather: .clear),
        ]
        let snapshot = ReadoutFixtures.snapshot(weather: .cloudy, timeline: timeline)
        let readout = try #require(forecast(WeatherReadout.make(snapshot: snapshot, at: now)))
        #expect(readout.title == .until(.cloudy, at(2)))
        #expect(readout.next.first?.weather == .rain)
        #expect(SceneTimelineBuilder.parameters(at: at(2), snapshot: snapshot).weather == .rain, "画面在并列时刻取的也是先出现的那条")
    }

    @Test("天空空白（没有睡眠记录、没有预报）或没有快照（锁定、首跑前）：还没有")
    func emptySkyIsPending() {
        #expect(WeatherReadout.make(snapshot: nil, at: now) == .waiting)
        #expect(WeatherReadout.make(snapshot: ReadoutFixtures.snapshot(weather: nil, sketch: [.emptySky]), at: now) == .waiting)
        let timeline = [WeatherTransition(at: at(-1), weather: .clear)]
        #expect(WeatherReadout.make(snapshot: ReadoutFixtures.snapshot(timeline: timeline, sketch: [.emptySky, .dashedGround]), at: now) == .waiting)
        #expect(WeatherReadout.make(snapshot: ReadoutFixtures.snapshot(weather: nil), at: now) == .waiting)
    }
}
