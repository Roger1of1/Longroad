import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// The timeline of the widget he lives in (26 December 2026, D-UI-31; docs/handoffs/living-widget.md, "The day"): what the day has him do, his
/// night, the picture that waits, the touch, and what VoiceOver says over it all.
@Suite("The living widget: its day on the Home Screen")
struct DrawnFigureLifeTests {

    private static let clips: DrawnFigureClips = DrawnFigureProgrammeTests.table

    private func picture(
        _ posture: Posture = .walking, age: FigureAgeLevel = .middle, spirit: SpiritBand = .steady, recovering: Bool = false, focusActive: Bool = false,
        weather: Weather = .clear, at date: Date = Fixture.at(hour: 10)
    ) -> SceneWidgetEntry {
        let parameters = SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: weather, body: .level, spirit: spirit.spirit, posture: posture,
            keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "Take a 25-min walk", ageLine: "", sceneVersion: SceneEngine.version,
            figureAge: age, recovering: recovering
        )
        return SceneWidgetEntry(
            date: date, parameters: parameters, showsAgeLine: false, focusActive: focusActive, focusTimer: nil, placeholder: nil
        ).pictured
    }

    private func life(
        _ entries: [SceneWidgetEntry], now: Date, bedtime: Date? = nil, settledAt: Date? = nil, record: DrawnFigureRecord? = nil,
        touch: WidgetTouch? = nil, choice: DrawnFigureLife.Choice = DrawnFigureLife.Choice(), weight: DrawnFigureWeight = .whole, since: Date? = nil
    ) throws -> DrawnFigureLife {
        let timeline = SceneWidgetTimeline(entries: entries, policy: .atEnd, bedtime: bedtime, settledAt: settledAt)
        return try #require(DrawnFigureLife(
            timeline, clips: Self.clips, calendar: Fixture.calendar, language: .en, now: now, build: "1", record: record, touch: touch, choice: choice,
            weight: weight, since: since
        ) { $0.parameters.figureAge })
    }

    /// What the system has to draw and keep of it (the second in which a cold start stands still is one picture).
    private func texts(_ life: DrawnFigureLife) -> Int {
        life.entries.reduce(0) { $0 + $1.minute.texts }
    }

    private func posture(_ life: DrawnFigureLife, at date: Date) -> DrawnFigurePosture? {
        life.entries.last { $0.date <= date }?.minute.posture(at: DrawnFigureMinute.tenths(at: date))
    }

    /// A day as the app draws it ahead: the half hours of the dusk, rain from ten past six on, and the picture that waits from four on.
    private func aWholeDay(_ age: FigureAgeLevel, from now: Date) -> [SceneWidgetEntry] {
        let hours: [Double] = [17, 17.5, 18, 18 + 1.0 / 6, 18.5, 19, 19.5, 20]
        let dusk: [SceneWidgetEntry] = hours.map { hour in
            picture(age: age, weather: hour > 18 ? .rain : .clear, at: Fixture.at(hour: hour))
        }
        let first: SceneWidgetEntry = picture(age: age, at: now)
        return [first] + dusk.filter { $0.date > now } + [.placeholder(.stale, at: Fixture.at(day: 1, hour: 4))]
    }

    private func shown(_ life: DrawnFigureLife, at date: Date) throws -> DrawnFigureLife.Entry {
        try #require(life.entries.last { $0.date <= date })
    }

    /// What stands on the screen at the tenth `tenth` for somebody who has touched him: the toggle's other state, or where that is empty he himself.
    private func touched(_ entry: DrawnFigureLife.Entry, at tenth: Int) -> (pack: DrawnFigurePack, picture: Int) {
        entry.looks == nil ? entry.minute.due(at: tenth) : DrawnFigureLooks.due(at: tenth, in: entry.minute, clips: Self.clips)
    }

    private func light(at date: Date) -> SceneDaylight { SceneDaylight(at: date, calendar: Fixture.calendar) }

    @Test("nobody asks again until the next morning: the dusk and its rain come, he sits down, sleeps, and sets out again waiting for the day, each at its hour, and by himself for as long as somebody may be looking")
    func nobodyAsks() throws {
        for age in FigureAgeLevel.allCases {
            for hour in [14.08, 14.7, 16.33, 17.67] {
                let now: Date = Fixture.at(hour: hour)
                let life = try life(aWholeDay(age, from: now), now: now)
                let what = "\(age), made at \(hour)"
                let hasNight: Bool = Self.clips.held(age, .sleep) != nil
                #expect(try shown(life, at: Fixture.at(hour: 19)).scene.parameters.weather == .rain, "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 19)) == .walk, "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 21.5)) == .walk, "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 22.5)) == .seat, "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 23.5)) == (hasNight ? .sleep : .seat), "\(what)")
                #expect(try shown(life, at: Fixture.at(hour: 28.1)).scene.placeholder == .stale, "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 29)) == (hasNight ? .sleep : .seat), "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 30.1)) == .walk, "\(what)")
                // (Between eight and ten the night may still be the dusk's: of a late system's entries only the ones that matter are kept.)
                for look in [23.5, 26, 28.5, 31.6, 33] {
                    let date: Date = Fixture.at(hour: look)
                    #expect(try light(at: shown(life, at: date).date.addingTimeInterval(1)) == light(at: date), "\(what), looked at at \(look)")
                }
                // The night falls between six and half past seven, and the picture is painted as the night from seven on.
                for look in stride(from: 17.05, to: 20, by: 0.1) where Fixture.at(hour: look) > life.reload {
                    let paintsNight: Bool = try light(at: shown(life, at: Fixture.at(hour: look)).date).paintsNight
                    #expect(paintsNight == (look > 19), "\(what), looked at at \(look)")
                }
                let later: [DrawnFigureLife.Entry] = life.entries.filter { $0.date >= life.reload }
                #expect(!later.isEmpty && life.entries.count <= DrawnFigureLife.entriesAtMost + 1, "\(what)")
                let seen: Date = life.reload.addingTimeInterval(DrawnFigureLife.waysWithin)
                for (one, next) in zip(life.entries, life.entries.dropFirst()) where hasNight && next.date < seen {
                    let tenth: Int = DrawnFigureMinute.tenths(at: next.date)
                    #expect(one.minute.posture(at: tenth) == next.minute.posture(at: tenth), "\(what): a jump at \(next.date)")
                }
            }
        }
    }

    @Test("a course that ends while he sits by the road for a while: if nobody asks he still gets up and walks on")
    func heGoesOn() throws {
        var found = 0
        for minutes in stride(from: 0, to: 360, by: 5) {
            let now: Date = Fixture.at(hour: 9 + Double(minutes) / 60)
            let life = try life(aWholeDay(.old, from: now), now: now)
            guard let last = life.entries.last(where: { $0.date < life.reload }), posture(life, at: last.date) == .seat else { continue }
            found += 1
            #expect(posture(life, at: life.reload.addingTimeInterval(120)) == .walk, "made at \(now)")
        }
        #expect(found > 0)
    }

    @Test("more changes than a timeline bears: what he does is kept, then the light, and what is left out comes with the next one")
    func thinned() {
        func news(_ hour: Double, _ posture: DrawnFigurePosture, _ weather: Weather = .rain, waits: Bool = false) -> DrawnFigureNews {
            let date: Date = Fixture.at(hour: hour)
            let mood = DrawnFigureMood(age: .middle, posture: posture)
            let entry: SceneWidgetEntry = waits ? .placeholder(.stale, at: date) : picture(weather: weather, at: date)
            return DrawnFigureNews(at: DrawnFigureMinute.tenths(at: date), mood: mood, picture: entry, light: light(at: date))
        }
        let first: DrawnFigureNews = news(14, .walk, .clear)
        let dusk: [DrawnFigureNews] = [
            news(17, .walk, .clear), news(17.5, .walk, .clear), news(18, .walk, .clear), news(18.25, .walk), news(18.5, .walk), news(19, .walk), news(19.5, .walk)
        ]
        let night: [DrawnFigureNews] = [news(20, .seat), news(23, .sleep), news(28, .sleep, waits: true), news(30, .seat, waits: true)]
        let all: [DrawnFigureNews] = dusk + night + [news(31.5, .seat, waits: true)]
        func hours(_ atMost: Int) -> [Double] {
            DrawnFigureNews.kept(all, after: first, atMost: atMost).map { Double($0.at - DrawnFigureMinute.tenths(at: Fixture.day0)) / 36_000 }
        }
        #expect(hours(12) == [17, 17.5, 18, 18.25, 18.5, 19, 19.5, 20, 23, 28, 30, 31.5])
        #expect(hours(8) == [17.5, 18.5, 19, 20, 23, 28, 30, 31.5], "at seven the night is painted")
        #expect(hours(4) == [20, 23, 28, 30] && hours(0) == [])
        #expect(DrawnFigureNews.kept([news(14.5, .walk, .clear), news(15, .walk, .clear)], after: first, atMost: 8) == [], "nothing is new")
        #expect(DrawnFigureNews.kept([news(14.5, .walk), news(15, .walk)], after: first, atMost: 8).count == 1, "the rain once")
    }

    @Test("the next timeline goes on from what is on the screen, whenever the system comes for it: the record holds every entry")
    func theRecord() throws {
        for age in FigureAgeLevel.allCases {
            let now: Date = Fixture.at(hour: 15.05)
            let one = try life(aWholeDay(age, from: now), now: now)
            let moving: [DrawnFigureLife.Entry] = one.entries
            #expect(one.record.shown.dropFirst().map(\.at) == moving.dropFirst().map { DrawnFigureMinute.tenths(at: $0.date) })
            #expect(one.record.ends == DrawnFigureMinute.tenths(at: one.reload))
            for look in [17.71, 20.4, 23.31, 28.52, 30.6, 33.03] {
                let date: Date = Fixture.at(hour: look)
                let day: [SceneWidgetEntry] = look < 28 ? aWholeDay(age, from: date) : [.placeholder(.stale, at: date)]
                let next = try #require(try life(day, now: date, record: one.record).entries.first)
                let tenth: Int = DrawnFigureMinute.tenths(at: date)
                let before = try shown(one, at: date).minute.due(at: tenth)
                let after = next.minute.due(at: tenth)
                #expect(before.pack == after.pack && before.picture == after.picture, "\(age), asked again at \(look)")
            }
        }
        // A record from before its last field is read as one that does not say how far the day was laid.
        let kept = try life(aWholeDay(.middle, from: Fixture.at(hour: 12)), now: Fixture.at(hour: 12)).record
        var fields = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(kept)) as? [String: Any])
        #expect(fields.removeValue(forKey: "ends") != nil)
        let old = try JSONDecoder().decode(DrawnFigureRecord.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(old.ends == nil && old.shown == kept.shown && old.build == kept.build)
    }

    @Test("an answer begins when it can be seen: for the time the phone needs to draw it nothing differs from what is on the screen since the touch; and its timeline is a short one")
    func seenFromItsBeginning() throws {
        let margin: Int = Self.clips.touch.margin
        #expect(margin >= 10, "a phone does not draw a timeline in less than a second")
        for age in FigureAgeLevel.allCases {
            for hour in [10.02, 12.37, 21.13, 24.6] {
                let now: Date = Fixture.at(hour: hour)
                let day: [SceneWidgetEntry] = aWholeDay(age, from: now)
                let before = try life(day, now: now)
                for (index, late) in [0.3, 0.8, 1.6, 3].enumerated() {
                    let touched: Date = now.addingTimeInterval(41.3 + 17.7 * Double(index))
                    let asked: Date = touched.addingTimeInterval(late)
                    let life = try life(day, now: asked, record: before.record, touch: WidgetTouch(at: touched, row: 1))
                    let what = "\(age) at \(hour), asked \(late) s after the touch"
                    #expect(life.answers == 1, "\(what)")
                    let first: DrawnFigureMinute = try #require(life.entries.first).minute
                    let start: Int = DrawnFigureMinute.tenths(at: asked)
                    // (A clip that would begin before he answers he does not begin: he is looking at us, `DrawnFigureProgramme.meeting`.)
                    func differs(_ tenth: Int) throws -> Bool {
                        let entry = try shown(before, at: DrawnFigureMinute.date(tenths: tenth))
                        guard entry.minute.stretch(at: tenth)?.act == nil || !Self.clips.isLook(first.posture(at: tenth)) else { return false }
                        return self.touched(entry, at: tenth) != first.due(at: tenth)
                    }
                    #expect(try !(start..<start + margin).contains(where: differs), "\(what): begins before it can be seen")
                    #expect(try (start + margin..<start + 150).contains(where: differs), "\(what): no answer")
                    let moving: [DrawnFigureRecord.Shown] = life.record.shown.filter { $0.at < life.record.ends ?? 0 }
                    #expect(moving.count <= DrawnFigureLife.partsAtMostTouched, "\(what)")
                    #expect(texts(life) <= DrawnFigureLife.Room.of(.whole).texts, "\(what): \(texts(life)) texts")
                }
            }
        }
    }

    @Test("touched shortly before the evening or the night: from one timeline to the next he sits down and falls asleep by himself, never at one stroke")
    func touchedBeforeAChange() throws {
        for age in [FigureAgeLevel.middle, .old] {
            for (hour, change) in [(21.55, 22.0), (21.7, 22), (21.9, 22), (22.4, 23), (22.6, 23), (22.9, 23)] {
                let now: Date = Fixture.at(hour: hour)
                let day: [SceneWidgetEntry] = aWholeDay(age, from: now)
                let before = try life(day, now: now)
                let touched: Date = now.addingTimeInterval(50)
                let over: Date = Fixture.at(hour: change).addingTimeInterval(120)
                for row in 1...3 {
                    let what = "\(age), touch \(row) at \(hour)"
                    var shown = try life(day, now: touched.addingTimeInterval(0.4), record: before.record, touch: WidgetTouch(at: touched, row: row))
                    #expect(shown.answers == row, "\(what)")
                    var entries: [DrawnFigureLife.Entry] = []
                    while shown.reload < over {
                        entries += shown.entries.filter { $0.date < shown.reload }
                        shown = try life(aWholeDay(age, from: shown.reload), now: shown.reload.addingTimeInterval(0.4), record: shown.record)
                    }
                    entries += shown.entries.filter { $0.date <= over }
                    let last = try #require(entries.last)
                    #expect(last.minute.posture(at: DrawnFigureMinute.tenths(at: over)) == (change < 23 ? .seat : .sleep), "\(what)")
                    for (one, next) in zip(entries, entries.dropFirst()) {
                        let tenth: Int = DrawnFigureMinute.tenths(at: next.date)
                        #expect(one.minute.posture(at: tenth) == next.minute.posture(at: tenth), "\(what): a jump at \(next.date)")
                    }
                }
            }
        }
    }

    @Test("what a finger shows over him is over him in every posture of the entry: it is drawn once for all of it")
    func overHim() throws {
        let all: [DrawnFigureClip.Tops] = Self.clips.clips.values.map(\.tops)
        let column: Int = try #require(all.first).column
        #expect(all.allSatisfy { $0.column == column && $0.from % column == 0 }, "one grid")
        typealias Tops = DrawnFigureClip.Tops
        #expect(Tops.highest([Tops(from: 0, column: 6, heights: [3, 5]), Tops(from: 6, column: 6, heights: [9, 1, 2])])
            == Tops(from: 0, column: 6, heights: [3, 9, 1, 2]))
        #expect(Tops.highest([]) == .none)
        for age in [FigureAgeLevel.middle, .old] {
            let now: Date = Fixture.at(hour: 21.9)
            let evening = try life(aWholeDay(age, from: now), now: now)
            let changes: [DrawnFigureMinute] = evening.entries.map(\.minute).filter { Set($0.stretches.map(\.posture)).count > 1 }
            #expect(!changes.isEmpty, "at ten he sits down")
            for minute in evening.entries.map(\.minute) {
                for posture in Set(minute.stretches.map(\.posture)) {
                    let his = try #require(Self.clips.held(age, posture)?.tops)
                    let first: Int = (his.from - minute.tops.from) / column
                    let isOver: Bool = his.heights.enumerated().allSatisfy { minute.tops.heights[first + $0.offset] >= $0.element }
                    #expect(isOver, "\(age): \(posture)")
                }
            }
        }
    }

    /// How many different pictures the simulator check sees in a minute from `date` on: 48 screenshots, one every 1.3 s (tools/widget-sim-check.sh).
    private func filmed(_ life: DrawnFigureLife, from date: Date) throws -> Int {
        let start: Int = DrawnFigureMinute.tenths(at: date)
        return Set(try (0..<48).map { shot -> String in
            let tenth: Int = start + 13 * shot
            let due = try shown(life, at: DrawnFigureMinute.date(tenths: tenth)).minute.due(at: tenth)
            return "\(due.pack.action.rawValue) \(due.picture)"
        }).count
    }

    @Test("the widget of a phone without a day yet moves in the simulator check's film whenever a Mac films it: by day he is out walking, at night he stirs")
    func withoutADay() throws {
        for tenth in 0..<240 {
            let now: Date = Fixture.at(hour: Double(tenth) / 10 + 0.013)
            let one = try life([.placeholder(.noScene, at: now)], now: now, weight: tenth.isMultiple(of: 2) ? .whole : .light)
            let isUp: Bool = (60..<220).contains(tenth)
            let films: [Int] = try [5, 21, 38].map { try filmed(one, from: now.addingTimeInterval($0)) }
            #expect((films.min() ?? 0) >= (isUp ? 10 : 3), "\(Double(tenth) / 10) h: \(films) pictures in 48 screenshots")
        }
    }

    @Test("a widget that has just come: for an hour he is up and out walking, at every hour and whatever the day is; then he does what the day has for him, and goes there by himself")
    func hisFirstHour() throws {
        let days: [(name: String, posture: Posture, then: DrawnFigurePosture)] = [("fine", .reading, .walk), ("resting", .resting, .seat), ("waiting", .standing, .walk)]
        for (number, hour) in stride(from: 0.4, to: 24, by: 1.7).enumerated() {
            let age: FigureAgeLevel = FigureAgeLevel.allCases[number % 3]
            let day = days[(number / 3) % 3]
            let since: Date = Fixture.at(hour: hour)
            let over: Date = since.addingTimeInterval(DrawnFigureLife.newFor)
            let what = "\(age), \(day.name), at \(hour) h"
            var now: Date = since
            var record: DrawnFigureRecord?
            var asked = 0
            var parts: [DrawnFigureProgramme.Part] = []
            while now < over.addingTimeInterval(1_200) {
                let shown: SceneWidgetEntry = day.name == "waiting" ? .placeholder(.noScene, at: now) : picture(day.posture, age: age, at: now)
                // (As the widget is given them: `aNewWidget`.)
                let weight: DrawnFigureWeight = record == nil ? .bare : asked == 1 ? .light : .whole
                let life = try life([shown], now: now, record: record, weight: weight, since: since)
                if weight < .whole {
                    // (A light one is more where his first hour ends in it on a day for resting: he sits down by himself.)
                    #expect(texts(life) <= (weight == .bare ? 300 : 850), "\(what), \(weight): \(texts(life)) texts")
                    let walks: [Int] = life.entries.map(\.minute).filter { $0.isRound && $0.posture(at: $0.begins) == .walk }.map(\.texts)
                    #expect(!walks.isEmpty && walks.allSatisfy { $0 <= (weight == .bare ? 60 : 120) }, "\(what), \(weight): \(walks)")
                    #expect(try filmed(life, from: now) >= 10, "\(what), \(weight): seen to move at once")
                }
                asked += 1
                let next: Date = (weight < .whole ? min(life.reload, now.addingTimeInterval(300)) : life.reload).addingTimeInterval(0.4)
                parts += life.entries.filter { $0.date < next }.map {
                    DrawnFigureProgramme.Part(at: DrawnFigureMinute.tenths(at: $0.date), minute: $0.minute)
                }
                record = life.record
                now = next
            }
            func posture(after seconds: TimeInterval) -> DrawnFigurePosture? {
                let at: Int = DrawnFigureMinute.tenths(at: since.addingTimeInterval(seconds))
                return parts.last { $0.at <= at }?.minute.posture(at: at)
            }
            let walks: Int = stride(from: 5, to: DrawnFigureLife.newFor - 5, by: 5).count { posture(after: $0) == .walk }
            #expect(walks >= 400, "\(what): he walks at \(walks) of 718 looks, the stops of his scenes apart")
            let then: Double = hour + 1.2
            let expected: DrawnFigurePosture = then.truncatingRemainder(dividingBy: 24) >= 23 || then.truncatingRemainder(dividingBy: 24) < 6 ? .sleep
                : then >= 22 ? .seat : day.then
            let held: Int = stride(from: 600.0, to: 1_100, by: 10).count { posture(after: DrawnFigureLife.newFor + $0) == expected }
            #expect(held >= 25, "\(what): \(expected) at \(held) of 50 looks after his first hour")
            for (one, two) in zip(parts, parts.dropFirst()) {
                let before = one.minute.due(at: two.at - 1), after = two.minute.due(at: two.at)
                let joins: Bool = one.minute.posture(at: two.at - 1) == two.minute.posture(at: two.at) || before.pack.action == after.pack.action
                #expect(joins, "\(what): at one stroke from \(before.pack.action.rawValue) to \(after.pack.action.rawValue)")
            }
        }
    }

    @Test("the touch test's old man walks at every hour, never the same picture for long, and answers at each")
    func theTouchTest() throws {
        for hour in 0..<24 {
            let now: Date = Fixture.at(hour: Double(hour) + 0.4)
            let day: [SceneWidgetEntry] = [picture(age: .old, at: now)]
            let walks = DrawnFigureLife.Choice.walking(.old)
            let one = try life(day, now: now, choice: walks)
            #expect(one.entries.allSatisfy { $0.minute.posture(at: DrawnFigureMinute.tenths(at: $0.date)) == .walk }, "\(hour)")
            let film: Int = try filmed(one, from: now.addingTimeInterval(20))
            #expect(film >= 10, "\(hour): \(film) pictures in 48 screenshots")
            let touched: Date = now.addingTimeInterval(80)
            let touch = WidgetTouch(at: touched, row: 1)
            #expect(try life(day, now: touched.addingTimeInterval(0.4), record: one.record, touch: touch, choice: walks).answers == 1, "\(hour)")
        }
    }

    @Test("a day's timeline: its entries are bounded, asked again within two hours, each new day of UTC with an entry of its own, and he waits for tomorrow if nobody asks")
    func aDay() throws {
        for hour in stride(from: 0.0, to: 24, by: 0.7) {
            let now: Date = Fixture.at(day: 1, hour: hour)
            let ends: Date = SceneWidgetPlanner.horizon(after: now, calendar: Fixture.calendar)
            let life = try life([picture(at: Fixture.at(hour: 5)), .placeholder(.stale, at: ends)], now: now)
            // Beside them the second in which a cold start stands still: no timer runs in it.
            let moving: Int = life.entries.count
            #expect(moving <= DrawnFigureLife.entriesAtMost && life.entries.count <= moving + 1, "\(hour)")
            #expect(life.entries.first?.date == DrawnFigureMinute.date(tenths: DrawnFigureMinute.tenths(at: now)))
            #expect(life.reload > now && life.reload <= now.addingTimeInterval(DrawnFigureTimeline.renewal))
            #expect(zip(life.entries, life.entries.dropFirst()).allSatisfy { $0.date < $1.date })
            #expect(life.entries.contains { $0.scene.placeholder == .stale && abs($0.date.timeIntervalSince(ends)) <= 60 }, "\(hour)")
            for (one, next) in zip(life.entries, life.entries.dropFirst()) {
                let counts: TimeInterval = next.date.timeIntervalSince(DrawnFigureMinute.reference(for: one.date))
                #expect(counts <= 86_400 + 3_600, "\(hour): a timer counts \(counts) s")
            }
        }
    }

    @Test("what the day has him do: he walks until ten, or an hour before bedtime where that is known, sits until it, sleeps from it on, and with the morning he is up and out")
    func hisDay() throws {
        let ends: Date = Fixture.at(day: 1, hour: 4)
        let day: [SceneWidgetEntry] = [picture(at: Fixture.at(hour: 6)), .placeholder(.stale, at: ends)]
        func at(_ hour: Double, bedtime: Date? = nil, settledAt: Date? = nil) throws -> DrawnFigurePosture? {
            let date: Date = Fixture.at(hour: hour)
            return try posture(life(day, now: date, bedtime: bedtime, settledAt: settledAt), at: date)
        }
        let hours: [DrawnFigurePosture?] = try [at(12), at(20.5), at(21.9), at(22.5), at(23.5), at(27)]
        #expect(hours == [.walk, .walk, .walk, .seat, .sleep, .sleep])
        #expect(try at(28.5) == .sleep, "the picture that waits is his night's until six")
        #expect(try at(30.5) == .walk, "then he waits for the day on his way")
        // The usual bedtime where it is known, the evening's of every day.
        let late: Date = Fixture.at(hour: 24.75)
        let nights: [DrawnFigurePosture?] = try [at(23.5, bedtime: late), at(24, bedtime: late), at(24.9, bedtime: late)]
        #expect(nights == [.walk, .seat, .sleep])
        let early: Date = Fixture.at(hour: 22)
        let evenings: [DrawnFigurePosture?] = try [at(20.8, bedtime: early), at(21.2, bedtime: early), at(22.2, bedtime: early)]
        #expect(evenings == [.walk, .seat, .sleep])
        let morning: [SceneWidgetEntry] = [picture(at: Fixture.at(day: 1, hour: 5.2))]
        let up = try life(morning, now: Fixture.at(day: 1, hour: 5.4), bedtime: Fixture.at(day: 1, hour: 23), settledAt: Fixture.at(day: 1, hour: 5.1))
        #expect(posture(up, at: Fixture.at(day: 1, hour: 5.4)) == .seat)
        let still = try life(morning, now: Fixture.at(day: 1, hour: 5.4), bedtime: Fixture.at(day: 1, hour: 23), settledAt: Fixture.at(hour: 7))
        #expect(posture(still, at: Fixture.at(day: 1, hour: 5.4)) == .sleep, "a picture made in the night is not the morning's")
    }

    @Test("a whole day, one timeline after another, however late the system comes for each: he is never still for long, and no timeline is heavier than what the phone has moved",
          arguments: DrawnFigureWeight.allCases)
    func neverStill(weight: DrawnFigureWeight) throws {
        let days: [(name: String, posture: Posture, spirit: SpiritBand)] = [
            ("fine", .reading, .steady), ("tired", .standing, .low), ("resting", .resting, .steady), ("waiting", .standing, .steady),
        ]
        for (index, age) in FigureAgeLevel.allCases.enumerated() {
            for (number, day) in days.enumerated() {
                let late: Double = [0, 0.4, 1.3, 7, 61, 400][(3 * index + number) % 6]
                var now: Date = Fixture.at(hour: 6.3)
                var record: DrawnFigureRecord?
                var parts: [DrawnFigureProgramme.Part] = []
                var asked = 0
                var drawn = 0
                while now < Fixture.at(hour: 30) {
                    let shown: SceneWidgetEntry = day.name == "waiting" ? .placeholder(.noScene, at: now) : picture(day.posture, age: age, spirit: day.spirit, at: now)
                    let life = try life([shown] + (now < Fixture.at(hour: 28) ? [.placeholder(.stale, at: Fixture.at(hour: 28))] : []), now: now, record: record, weight: weight)
                    let what = "\(age), \(day.name), \(late) s late, at \(now.timeIntervalSince(Fixture.day0) / 3_600) h"
                    // (More than it may hold where he first has to come out of what is on the screen, or sits down.)
                    #expect(texts(life) <= (weight == .whole ? 1_700 : 1_000), "\(what): \(texts(life)) texts")
                    // (The ways from one posture to another are not round: they take what they take.)
                    #expect(weight == .whole || life.entries.allSatisfy { !$0.minute.isRound || $0.minute.isLight }, "\(what): a heavy minute")
                    // One that stays longer than it lasts weighs no more than sequence A did; the last one stays until the system comes.
                    for (entry, gone) in zip(life.entries, life.entries.dropFirst().map(\.date) + [.distantFuture]) {
                        #expect(entry.minute.isWithinBudget, "\(what)")
                        #expect(entry.minute.isWithinRoundBudget || gone.timeIntervalSince(entry.date) < 65, "\(what): \(entry.minute.bytes) bytes for long")
                    }
                    drawn += texts(life)
                    let next: Date = life.reload.addingTimeInterval(late)
                    parts += life.entries.filter { $0.date < next }.map {
                        DrawnFigureProgramme.Part(at: DrawnFigureMinute.tenths(at: $0.date), minute: $0.minute)
                    }
                    record = life.record
                    now = next
                    asked += 1
                }
                #expect(asked <= (weight == .whole ? 40 : 50), "\(age), \(day.name): asked for \(asked) timelines a day")
                #expect(drawn / asked <= (weight == .whole ? 1_200 : 650), "\(age), \(day.name): \(drawn / asked) texts in one of them")
                for (posture, found) in DrawnFigureProgrammeTests.still(parts) {
                    let hour: Double = DrawnFigureMinute.date(tenths: found.at).timeIntervalSince(Fixture.day0) / 3_600
                    #expect(found.tenths < 600, "\(age), \(day.name), \(late) s late, \(posture): \(Double(found.tenths) / 10) s from \(hour) h on")
                }
            }
        }
    }

    @Test("what the picture says he does: his breath after a workout, a run in one; tired or waiting for the day he walks as on any other; where a posture is not drawn for his age, the next true one")
    func moods() {
        func mood(_ entry: SceneWidgetEntry, _ age: FigureAgeLevel, evening: Bool = false, asleep: Bool = false) -> DrawnFigureMood {
            DrawnFigureMood(entry, age: age, isEvening: evening, isAsleep: asleep, clips: Self.clips)
        }
        #expect(mood(picture(.standing), .middle) == DrawnFigureMood(age: .middle, posture: .walk))
        #expect(mood(picture(.standing, spirit: .low), .middle) == DrawnFigureMood(age: .middle, posture: .walk, isTired: true))
        #expect(mood(picture(.resting), .old) == DrawnFigureMood(age: .old, posture: .seat))
        #expect(mood(picture(.standing, recovering: true), .child).posture == .knees)
        #expect(mood(picture(.standing, recovering: true), .middle).posture == .stand)
        #expect(mood(picture(.running), .child).posture == .run && mood(picture(.running), .old).posture == .walk)
        #expect(mood(picture(.reading, focusActive: true), .middle, asleep: true).posture == .seat, "a session is awake")
        #expect(mood(picture(.walking, focusActive: true), .middle, evening: true).posture == .walk)
        for waiting in [SceneWidgetPlaceholder.noScene, .stale, .unavailable, .needsAppUpdate] {
            #expect(mood(.placeholder(waiting, at: Fixture.at(hour: 9)), .middle) == DrawnFigureMood(age: .middle, posture: .walk), "\(waiting)")
        }
        #expect(mood(.placeholder(.locked, at: Fixture.at(hour: 9)), .child) == DrawnFigureMood(age: .child, posture: .seat), "the trial is over")
    }

    @Test("a touch: the timeline goes on where the screen is, he answers, and the record keeps it: asked again for another reason he does not answer twice")
    func aTouch() throws {
        let day: [SceneWidgetEntry] = [picture(at: Fixture.at(hour: 6))]
        let now: Date = Fixture.at(hour: 12.01)
        let before = try life(day, now: now)
        let touched: Date = now.addingTimeInterval(200)
        let asked: Date = touched.addingTimeInterval(0.4)
        let touch = WidgetTouch(at: touched, row: 1)
        let answered = try life(day, now: asked, record: before.record, touch: touch)
        let first = try #require(answered.entries.first)
        #expect(!first.minute.isRound || first.minute != before.entries.last { $0.date <= asked }?.minute, "he answers")
        let tenth: Int = DrawnFigureMinute.tenths(at: asked)
        let there: DrawnFigureLife.Entry = try shown(before, at: asked)
        let shown: DrawnFigureMinute = there.minute
        #expect(first.minute.due(at: tenth) == self.touched(there, at: tenth))
        // Two seconds later the app writes: the same minute goes on.
        let again = try life(day, now: asked.addingTimeInterval(2), record: answered.record, touch: touch)
        let on: DrawnFigureMinute = try #require(again.entries.first).minute
        let next: Int = DrawnFigureMinute.tenths(at: try #require(answered.entries.dropFirst().first).date)
        #expect((tenth + 20..<next).allSatisfy { on.due(at: $0) == first.minute.due(at: $0) })
        // An old touch, and one from a clock that was set back, are not answered.
        for other in [touched.addingTimeInterval(-600), touched.addingTimeInterval(60)] {
            #expect(try life(day, now: asked, record: before.record, touch: WidgetTouch(at: other, row: 1)).entries.first?.minute == shown)
        }
        #expect(before.answers == nil && answered.answers == 1 && again.answers == nil, "what the stopwatch measures")
        // Another build's record is not this one's.
        let old = DrawnFigureRecord(build: "0", at: 0, parts: [], answered: nil)
        #expect(try life(day, now: asked, record: old).entries.first?.minute == shown)
        let stored = try JSONDecoder().decode(DrawnFigureRecord.self, from: JSONEncoder().encode(answered.record))
        #expect(stored == answered.record)
    }

    @Test("he does not greet a finger the same way twice running: each row of touches takes the table's next order of answers, and in a row none comes twice before the last")
    func neverTheSameGreeting() throws {
        let rule: DrawnFigureTouchRule = Self.clips.touch
        #expect(rule.orders.count > 1 && rule.orders.allSatisfy { Set($0).count == $0.count && $0.last == rule.orders[0].last })
        #expect((1...6).map { rule.answer(row: $0, earlier: 0) } == rule.orders[0] + [4, 4] && DrawnFigureTouchRule().answer(row: 3, earlier: 9) == 3)
        for age in FigureAgeLevel.allCases {
            for hour in [10.3, 22.6] {
                let now: Date = Fixture.at(hour: hour)
                let day: [SceneWidgetEntry] = aWholeDay(age, from: now)
                let before = try life(day, now: now)
                let touched: Date = now.addingTimeInterval(41.3)
                let asked: Date = touched.addingTimeInterval(0.4)
                let greetings: [[String]] = try (0...rule.orders.count).map { earlier in
                    let life = try life(day, now: asked, record: before.record, touch: WidgetTouch(at: touched, row: 1, earlier: earlier))
                    #expect(life.answers == 1)
                    let first: DrawnFigureMinute = try #require(life.entries.first).minute
                    return first.stretches.compactMap { $0.act?.rawValue }.filter { !$0.lowercased().contains("blink") }
                }
                for (one, next) in zip(greetings, greetings.dropFirst()) { #expect(one != next, "\(age) at \(hour): \(greetings)") }
                #expect(greetings.first == greetings.last && Set(greetings).count == 3, "\(age) at \(hour): \(greetings)")
            }
        }
    }

    @Test("touches in a row: within a minute of the last one they count on, after a minute of peace they begin again; each widget its own")
    func theRow() throws {
        let start: Date = Fixture.at(hour: 9)
        func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }
        let one = WidgetTouch.after(nil, at: start, peace: 60)
        let two = WidgetTouch.after(one, at: after(59), peace: 60)
        #expect(one.row == 1 && two == WidgetTouch(at: after(59), row: 2))
        #expect(WidgetTouch.after(two, at: after(119), peace: 60) == WidgetTouch(at: after(119), row: 1, earlier: 1))
        #expect(WidgetTouch.after(two, at: start, peace: 60) == WidgetTouch(at: start, row: 1, earlier: 1), "the clock was set back")
        let third = WidgetTouch.after(WidgetTouch(at: after(200), row: 3, earlier: 7), at: after(203), peace: 60)
        #expect(third == WidgetTouch(at: after(203), row: 4, earlier: 7), "one row of touches")
        let name = "DrawnFigureLifeTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        WidgetTouch.touch(widget: "small", at: start, peace: 60, in: defaults)
        WidgetTouch.touch(widget: "small", at: after(3), peace: 60, in: defaults)
        WidgetTouch.touch(widget: "medium", at: after(4), peace: 60, in: defaults)
        #expect(WidgetTouch.stored(widget: "small", in: defaults) == WidgetTouch(at: after(3), row: 2))
        #expect(WidgetTouch.stored(widget: "medium", in: defaults)?.row == 1 && WidgetTouch.stored(widget: "large", in: defaults) == nil)
        defaults.set(Data("{\"small\":{\"at\":1,\"row\":3}}".utf8), forKey: WidgetCoreConstants.Defaults.touchKey)
        #expect(WidgetTouch.stored(widget: "small", in: defaults) == WidgetTouch(at: Date(timeIntervalSince1970: 1), row: 3), "from before the rows were counted")
        defaults.set(Data("{\"at\":1,\"size\":\"small\",\"answers\":3}".utf8), forKey: WidgetCoreConstants.Defaults.touchKey)
        #expect(WidgetTouch.stored(widget: "small", in: defaults) == nil, "what the widget with words kept")
    }

    @Test("VoiceOver: the day's sentence and the whole picture by its names; over a picture that waits, what it waits for; no word, button or caption of its own")
    func theLabel() throws {
        let now: Date = Fixture.at(hour: 12)
        let entry = try #require(try life([picture(at: now)], now: now).entries.first).scene
        #expect(entry.spoken?.hasPrefix("Take a 25-min walk") == true && entry.spoken?.contains("High energy") == true, "\(entry.spoken ?? "")")
        #expect(!entry.showsFocusButton && !entry.allowsAgeLineTap && entry.caption(maxSubtitleCharacters: 80, language: .en) == nil)
        let waiting = try #require(try life([.placeholder(.noScene, at: now)], now: now).entries.first).scene
        #expect(waiting.spoken == WidgetCopy.openApp.en && waiting.caption(maxSubtitleCharacters: 80, language: .en) == nil)
    }

    /// One after another: what the widget shows from `date` on until its last entry.
    private func from(_ life: DrawnFigureLife, _ date: Date) -> [DrawnFigureLife.Entry] {
        let first: Int = life.entries.lastIndex { $0.date <= date } ?? 0
        return Array(life.entries[first...])
    }

    @Test("the trial ends and nothing is bought: from the next whole minute on nothing of the day is left, neither its picture nor how old he looked; he sits by the road and waits, sleeps at night, and VoiceOver says what unlocks it")
    func theTrialEnds() throws {
        let sentence: String = WidgetCopy.locked.text(.en)
        for age in FigureAgeLevel.allCases {
            // While the timeline lasts, after it (the system is late), in the evening, when he sits already, and at night; not on a whole minute.
            for (made, hour) in [(14.08, 14.51), (14.08, 15.94), (14.08, 19.29), (14.08, 23.61), (20.1, 20.71), (23.9, 24.43)] {
                let now: Date = Fixture.at(hour: made)
                let ends: Date = Fixture.at(hour: hour)
                let day = SceneWidgetTimeline(entries: aWholeDay(age, from: now), policy: .atEnd).capped(by: .trial(endsAt: ends))
                let life = try life(day.entries, now: now)
                let what = "\(age), ends at \(hour)"
                #expect(try shown(life, at: ends.addingTimeInterval(-1)).scene.placeholder == nil, "\(what)")
                #expect(try shown(life, at: ends.addingTimeInterval(-1)).minute.age == age, "\(what)")
                let locked: [DrawnFigureLife.Entry] = from(life, ends.addingTimeInterval(60))
                for entry in locked {
                    let picture: SceneParameters = entry.scene.parameters
                    #expect(entry.scene.placeholder == .locked, "\(what)")
                    #expect(picture == SceneWidgetPlaceholder.parameters.replacing(posture: picture.posture), "\(what)")
                    #expect(entry.minute.age == .child, "\(what)")
                    #expect(entry.scene.spoken == sentence, "\(what)")
                    #expect(!entry.scene.focusActive && entry.scene.session == nil && !entry.scene.showsAgeLine, "\(what)")
                }
                // A minute after that he has sat down, and at night he sleeps, as on any day.
                let isNight: Bool = hour > 22.5
                #expect(posture(life, at: ends.addingTimeInterval(180)) == (isNight ? .sleep : .seat), "\(what)")
                #expect(posture(life, at: Fixture.at(hour: 35)) == .seat, "\(what), the next morning")
            }
        }
    }

    @Test("locked from the start: the same, whatever the widget showed last, and it asks again within the hour")
    func locked() throws {
        let morning: Date = Fixture.at(hour: 9)
        let before = try life([picture(age: .old, at: morning)], now: morning)
        #expect(before.record.age == .old)
        let now: Date = Fixture.at(hour: 11)
        for record in [before.record, nil] {
            let life = try life(SceneWidgetTimeline.locked(at: now).entries, now: now, record: record)
            for entry in life.entries {
                #expect(entry.scene.placeholder == .locked)
                #expect(entry.minute.age == .child)
                #expect(entry.scene.spoken == "Unlock in Longroad")
            }
            #expect(posture(life, at: now.addingTimeInterval(120)) == .seat)
            #expect(life.reload <= now.addingTimeInterval(DrawnFigureTimeline.placeholderRetry))
            #expect(life.answers == nil)
        }
        // A missing day is another thing: while he waits for that he stays who he was.
        let missing = try life([.placeholder(.stale, at: now)], now: now, record: before.record)
        #expect(missing.entries.allSatisfy { $0.minute.age == .old && $0.scene.spoken == "Open Longroad" })
    }

    @Test("a trial that ends some day adds nothing to a widget that waits: no entry for the days until then")
    func aTrialFarOff() throws {
        let now: Date = Fixture.at(day: 1, hour: 8)
        let waiting = SceneWidgetTimeline(entries: [.placeholder(.stale, at: now)], policy: .never)
        let plain = try life(waiting.entries, now: now)
        let far = try life(waiting.capped(by: .trial(endsAt: Fixture.at(day: 12, hour: 9))).entries, now: now)
        #expect(far.entries == plain.entries && far.reload == plain.reload)
        let near = try life(waiting.capped(by: .trial(endsAt: Fixture.at(day: 1, hour: 9.2))).entries, now: now)
        #expect(try shown(near, at: Fixture.at(day: 1, hour: 9.1)).scene.placeholder == .stale)
        // Nothing that is drawn changes there, but what VoiceOver says does.
        let locked: DrawnFigureLife.Entry = try shown(near, at: Fixture.at(day: 1, hour: 9.3))
        #expect(locked.scene.placeholder == .locked && locked.scene.spoken == "Unlock in Longroad")
    }

    /// The timelines of a new widget from `since` on, one after another as the widget asks for them (Widget/DrawnFigure/DrawnFigureTimelineProvider.swift),
    /// where the phone draws each to its end if `draws` says so; else its process ends on the way.
    private func ladder(
        from since: Date, count: Int, age: FigureAgeLevel = .child, draws: (DrawnFigureWeight) -> Bool
    ) throws -> [(weight: DrawnFigureWeight, life: DrawnFigureLife, asks: Date)] {
        var found: [(weight: DrawnFigureWeight, life: DrawnFigureLife, asks: Date)] = []
        var now: Date = since
        var receipt: DrawnFigureReceipt?
        for number in 0..<count {
            let next = DrawnFigureReceipt.next(after: receipt, build: "1", process: "\(number)", now: now)
            let life = try life(aWholeDay(age, from: now), now: now, record: found.last?.life.record, weight: next.weight, since: next.since)
            var made = DrawnFigureReceipt(build: "1", made: now, process: "\(number)", next: next, entries: life.entries.count, texts: texts(life))
            for place in 0..<(draws(next.weight) ? life.entries.count : 1) { _ = made.drew(place, still: nil) }
            receipt = made
            now = next.soon(after: now).map { min($0, life.reload) } ?? life.reload
            found.append((next.weight, life, now))
        }
        return found
    }

    @Test("a new widget: the first thing the phone is given is him walking and nothing else, a fifth of what it has moved, from its first entry on; then a step more with every timeline it draws")
    func aNewWidget() throws {
        for (number, hour) in [0.3, 7.5, 12.01, 18.4, 22.6].enumerated() {
            let age: FigureAgeLevel = FigureAgeLevel.allCases[number % 3]
            let since: Date = Fixture.at(hour: hour).addingTimeInterval(0.37)
            let what = "\(age) at \(hour) h"
            let all = try ladder(from: since, count: 6, age: age) { _ in true }
            #expect(all.prefix(3).map(\.weight) == [.bare, .light, .whole] && all.dropFirst(3).allSatisfy { $0.weight == .whole }, "\(what)")
            #expect(all[0].asks.timeIntervalSince(since) == 300, "\(what): and asks for more in five minutes")
            let first: DrawnFigureLife = all[0].life
            #expect(texts(first) <= 300 && first.entries.count <= 5, "\(what): \(texts(first)) texts")
            for entry in first.entries {
                #expect(entry.minute.texts == 60 && entry.minute.bytes <= 12_000_000 && entry.minute.isRound, "\(what)")
                #expect(entry.minute.stretches.allSatisfy { $0.act == nil && $0.posture == .walk }, "\(what)")
            }
            #expect(first.entries[0].date.timeIntervalSince(since) <= 0, "\(what): from the first moment on")
            #expect(try filmed(first, from: since) >= 10, "\(what)")
            #expect(try filmed(first, from: since.addingTimeInterval(86_400)) >= 10, "\(what): and if the system never comes again, tomorrow too")
        }
    }

    @Test("a phone that does not draw a light timeline to its end: he only walks, whatever the hour, and waves at a finger; nothing of it is heavier than that")
    func onlyWalking() throws {
        for (number, hour) in [3.2, 12.0, 21.9, 23.5].enumerated() {
            let age: FigureAgeLevel = FigureAgeLevel.allCases[number % 3]
            let all = try ladder(from: Fixture.at(hour: hour), count: 8, age: age) { $0 == .bare }
            #expect(all.map(\.weight) == [.bare, .light, .bare, .light, .bare, .bare, .bare, .bare], "\(age): twice, and then no more")
            let last = try #require(all.last)
            #expect(last.life.entries.allSatisfy { $0.minute.texts == 60 && $0.minute.posture(at: 0) == .walk }, "\(age), hours later")
            #expect(last.life.reload.timeIntervalSince(all[6].asks) >= DrawnFigureTimeline.placeholderRetry, "\(age): no hurry any more")
            let touched: Date = all[6].asks.addingTimeInterval(100)
            let asked: Date = touched.addingTimeInterval(0.8)
            for row in 1...4 {
                let touch = WidgetTouch(at: touched, row: row)
                let answered = try life(aWholeDay(age, from: asked), now: asked, record: last.life.record, touch: touch, weight: .bare)
                let acts: Set<String> = Set(answered.entries.flatMap(\.minute.stretches).compactMap { $0.act?.rawValue })
                #expect(answered.answers == row && acts == ["lookWaveWalk"], "\(age), touch \(row): \(acts)")
                #expect(texts(answered) <= 480 && answered.entries.allSatisfy(\.minute.isWithinRoundBudget), "\(age): \(texts(answered)) texts")
                #expect(answered.entries.dropFirst().allSatisfy { $0.minute.texts == 60 }, "\(age): and he walks on")
            }
        }
    }

    @Test("a widget that has not moved lately, or whose record cannot be read, moves from its first entry on as any other")
    func neverStillAtFirst() throws {
        let now: Date = Fixture.at(hour: 12).addingTimeInterval(0.37)
        let day: [SceneWidgetEntry] = [picture(at: Fixture.at(hour: 6))]
        for weight in DrawnFigureWeight.allCases {
            let cold = try life(day, now: now, weight: weight)
            let old = DrawnFigureRecord(build: "0", at: cold.record.at, parts: [], answered: nil)
            for life in [cold, try life(day, now: now, record: old, weight: weight)] {
                #expect(life.entries[0].date <= now && life.entries[0].minute.texts >= 60, "\(weight)")
                #expect(try filmed(life, from: now) >= 10, "\(weight)")
            }
        }
    }

    @Test("a tester's pick: written and read back; a posture, a scene, a layer left out; what the table has not is his day as it is")
    func aTestersPick() throws {
        for posture in DrawnFigurePosture.allCases {
            let pick = DrawnFigureTesterPick.held(.middle, posture)
            #expect(DrawnFigureTesterPick(rawValue: pick.rawValue) == pick)
        }
        #expect(Self.clips.scenes.allSatisfy { DrawnFigurePosture(rawValue: $0.name) == nil && $0.name != "off" }, "no scene is named as a posture")
        for scene in Self.clips.scenes {
            for age in scene.ages where Self.clips.plays(scene.steps, age) {
                let pick = DrawnFigureTesterPick.scene(age, scene.name)
                #expect(DrawnFigureTesterPick(rawValue: pick.rawValue) == pick)
                let choice: DrawnFigureLife.Choice = pick.choice(in: Self.clips)
                #expect(choice.scene == scene.name && choice.mood == DrawnFigureMood(age: age, posture: scene.on))
            }
        }
        for layer in DrawnFigureTesterPick.Layer.allCases {
            let pick = DrawnFigureTesterPick.without(layer)
            #expect(DrawnFigureTesterPick(rawValue: pick.rawValue) == pick && pick.leavesOut(layer))
            let choice: DrawnFigureLife.Choice = pick.choice(in: Self.clips)
            #expect(choice.mood == nil && choice.hasScenes == (layer != .scenes) && choice.hasBlinks == (layer != .blinks))
            #expect(choice.looks == (layer == .looks ? .none : layer == .walkingLook ? .still : .all))
        }
        for unknown in ["", "middle", "middle.", "giant.walk", "off.sky", ".walk"] {
            #expect(DrawnFigureTesterPick(rawValue: unknown) == nil, "\(unknown)")
        }
        #expect(DrawnFigureTesterPick.held(.middle, .faceWalk).choice(in: Self.clips) == DrawnFigureLife.Choice(), "he looks at a finger, not all day")
        let gone: DrawnFigureTesterPick = try #require(DrawnFigureTesterPick(rawValue: "middle.dance"))
        #expect(gone.choice(in: Self.clips).mood == nil && !gone.leavesOut(.scenes))
    }

    @Test("he looks at a finger in every entry of the day, in the minutes for a system that does not come too; not while he stands still, and what a tester leaves out nobody finds")
    func looks() throws {
        for age in FigureAgeLevel.allCases {
            for hour in [10.02, 19.9, 21.13] {
                let now: Date = Fixture.at(hour: hour)
                let day: [SceneWidgetEntry] = aWholeDay(age, from: now)
                let life = try life(day, now: now)
                for entry in life.entries {
                    #expect(entry.looks == DrawnFigureLooks(entry.minute, clips: Self.clips), "\(age) at \(hour)")
                    let canLook: Bool = entry.minute.stretches.contains { Self.clips.look(age, $0.posture) != nil }
                    #expect(entry.looks != nil || !canLook, "\(age) at \(hour): \(entry.date)")
                }
                // Without it he answers out of the walk or the rest itself.
                let choice = DrawnFigureLife.Choice(looks: .none)
                let without = try self.life(day, now: now, choice: choice)
                #expect(without.entries.allSatisfy { $0.looks == nil } && without.entries.map(\.minute) == life.entries.map(\.minute), "\(age) at \(hour)")
                let touched: Date = now.addingTimeInterval(60)
                let asked: Date = touched.addingTimeInterval(0.5)
                let answered = try self.life(day, now: asked, record: without.record, touch: WidgetTouch(at: touched, row: 1), choice: choice)
                let first = try #require(answered.entries.first)
                let tenth: Int = DrawnFigureMinute.tenths(at: asked)
                let went = try shown(without, at: asked).minute.due(at: tenth)
                #expect(answered.answers == 1 && first.looks == nil && first.minute.due(at: tenth) == went, "\(age) at \(hour)")
                // Only where he keeps still: no timer counts in the state a touch brings.
                let still = try self.life(day, now: now, choice: DrawnFigureLife.Choice(looks: .still))
                #expect(still.entries.compactMap(\.looks).flatMap(\.layers).allSatisfy { if case .held = $0.picture { true } else { false } }, "\(age) at \(hour)")
            }
        }
    }

    @Test("what a tester picks: always one posture, one scene every few minutes, no blinks")
    func aTestersChoice() throws {
        let now: Date = Fixture.at(hour: 12)
        let day: [SceneWidgetEntry] = [picture(at: now)]
        let old = DrawnFigureMood(age: .old, posture: .seat)
        let seated = try life(day, now: now, choice: DrawnFigureLife.Choice(mood: old, hasBlinks: false))
        #expect(seated.entries.allSatisfy { $0.minute.age == .old && $0.minute.texts == 1 })
        let scene = DrawnFigureLife.Choice(mood: DrawnFigureMood(age: .middle, posture: .walk), scene: "look")
        #expect(try life(day, now: now, choice: scene).entries.contains { $0.minute.stretches.contains { $0.act?.rawValue == "stop" } })
    }

    @Test("the usual bedtime, read from when the picture begins to rest; not from a rest after a workout or a very low morning; else the hour the day's advice asks for")
    func bedtimes() {
        func bedtime(
            _ posture: Posture = .walking, tier: SlopeTier = .steady, recovering: Bool = false, advice: DayAdvice? = nil, rests: Double? = nil, at hour: Double = 15
        ) -> Date? {
            let base = SceneParameters(
                slopeTier: tier, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: SpiritBand.steady.spirit, posture: posture,
                keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: advice == nil ? "" : "In bed by 11 PM", ageLine: "",
                sceneVersion: SceneEngine.version, recovering: recovering, advice: advice
            )
            let interval: PostureInterval? = rests.map {
                PostureInterval(start: Fixture.at(hour: $0), end: Fixture.at(hour: 28), posture: .resting, positionDelta: 0)
            }
            let snapshot = SceneSnapshot(
                base: base, generatedAt: Fixture.at(hour: hour), weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
                eveningSubtitle: nil, basePostureTimeline: interval.map { [$0] }
            )
            return SceneWidgetPlanner.bedtime(of: snapshot, calendar: Fixture.calendar)
        }
        #expect(bedtime(rests: 22.25) == Fixture.at(hour: 22.75) && bedtime(rests: 24.5) == Fixture.at(hour: 25))
        #expect(bedtime(.resting, at: 22.9) == Fixture.at(hour: 23.4), "made later than half an hour before it")
        #expect(bedtime() == nil && bedtime(.resting, recovering: true, at: 21) == nil && bedtime(.resting, tier: .recover, at: 21) == nil)
        #expect(bedtime(rests: 14) == nil, "no one's night begins in the afternoon")
        #expect(bedtime(advice: .bedtime(minuteOfDay: 22 * 60 + 30)) == Fixture.at(hour: 22.5))
        #expect(bedtime(advice: .bedtime(minuteOfDay: 30), at: 24.2) == Fixture.at(hour: 24.5) && bedtime(advice: .bedtime(minuteOfDay: 30)) == Fixture.at(hour: 24.5))
    }
}

/// Days nobody has written down (30 December 2026): what the widget of a phone is given may be anything the app's snapshot can say. No simulator check
/// has a day in it, and a day that stopped the provider would leave him standing in the placeholder for good.
extension DrawnFigureLifeTests {
    /// A snapshot put together at random, seen at `now` through the planner, as the provider gets it; one in eight times a picture that waits.
    private func anyDay(_ dice: inout SplitMix, made: Date, now: Date, calendar: Calendar) -> SceneWidgetTimeline {
        if dice.next(8) == 0 {
            let reasons = SceneWidgetPlaceholder.allCases
            return .placeholder(reasons[dice.next(reasons.count)], at: now, focusActive: dice.next(4) == 0)
        }
        func isSo(_ times: Int, in all: Int) -> Bool { dice.next(all) < times }
        func one<Kind>(_ all: [Kind]) -> Kind { all[dice.next(all.count)] }
        func around(_ hours: Int) -> Date { made.addingTimeInterval(Double(dice.next((hours + 6) * 3_600)) - 6 * 3_600) }
        func spells() -> [PostureInterval] {
            let starts: [Date] = (0..<dice.next(5)).map { _ in around(30) }.sorted()
            return starts.map { start in
                PostureInterval(start: start, end: start.addingTimeInterval(Double(1 + dice.next(20_000))), posture: one(Posture.allCases), positionDelta: 0)
            }
        }
        let advice: [DayAdvice?] = [nil, .walk(minutes: 25), .easyDay, .bedtime(minuteOfDay: dice.next(1_500))]
        let base = SceneParameters(
            slopeTier: one(SlopeTier.allCases), position: Double(dice.next(100)) / 100, projectedPosition: nil, weather: one(Weather.allCases), body: .level,
            spirit: one([SpiritBand.high, .steady, .low, .drained]).spirit, posture: one(Posture.allCases), keyframePhase: Double(dice.next(100)) / 100, sketch: [],
            figureOpacity: 1, subtitle: "Take a 25-min walk", ageLine: "", sceneVersion: SceneEngine.version,
            figureAge: one([nil, .child, .middle, .old]), recovering: isSo(1, in: 6), advice: one(advice)
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: made,
            weatherTimeline: (0..<dice.next(7)).map { _ in around(30) }.sorted().map { WeatherTransition(at: $0, weather: one(Weather.allCases)) },
            postureTimeline: spells(), eveningEntryAt: isSo(1, in: 2) ? around(24) : nil, ageLineUntil: isSo(1, in: 4) ? around(2) : nil,
            eveningSubtitle: isSo(1, in: 2) ? "In bed by 11 PM" : nil, basePostureTimeline: isSo(2, in: 3) ? spells() : nil,
            recoveringUntil: isSo(1, in: 4) ? around(12) : nil, eveningAdvice: one(advice), figureAgeSetAt: isSo(3, in: 4) ? around(1) : nil,
            lastNightUntil: isSo(1, in: 3) ? around(6) : nil
        )
        let focus: SceneWidgetFocus? = isSo(1, in: 5) ? SceneWidgetFocus(kind: one(FocusKind.allCases), start: around(20)) : nil
        return SceneWidgetPlanner.timeline(snapshot: snapshot, focus: focus, ageLineFlagUntil: nil, now: now, calendar: calendar).alone(calendar: calendar)
    }

    @Test("no day stops him: days put together at random, on phones round the world, asked again after a second, some minutes or when the system should come, with touches and lost records")
    func anyDayAtAll() throws {
        let places: [String] = [
            "America/Los_Angeles", "Asia/Shanghai", "Europe/London", "Asia/Kolkata", "Pacific/Chatham", "America/St_Johns", "UTC", "Pacific/Kiritimati",
        ]
        let days: Int = ProcessInfo.processInfo.environment["DV_SLOW_TESTS"] == "1" ? 2_000 : 60
        var dice = SplitMix(seed: 20_261_230)
        for number in 0..<days {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try #require(TimeZone(identifier: places[dice.next(places.count)]))
            let made = Date(timeIntervalSince1970: 1_798_000_000 + Double(dice.next(400 * 86_400)) + Double(dice.next(1_000)) / 1_000)
            var now: Date = made.addingTimeInterval(Double(dice.next(30 * 3_600)) + Double(dice.next(1_000)) / 1_000)
            let since: Date? = dice.next(2) == 0 ? nil : now.addingTimeInterval(-Double(dice.next(5_000)))
            var record: DrawnFigureRecord?
            for asked in 0..<5 {
                let day: SceneWidgetTimeline = anyDay(&dice, made: dice.next(4) == 0 ? now : made, now: now, calendar: calendar)
                let touch: WidgetTouch? = dice.next(3) > 0
                    ? nil : WidgetTouch(at: now.addingTimeInterval(-Double(dice.next(40_000)) / 1_000), row: 1 + dice.next(9), earlier: dice.next(30))
                let weight: DrawnFigureWeight = DrawnFigureWeight.allCases[dice.next(3)]
                let what = "day \(number), asked \(asked), \(weight)"
                let life = try #require(DrawnFigureLife(
                    day, clips: Self.clips, calendar: calendar, language: .en, now: now, build: "1", record: record, touch: touch, weight: weight,
                    since: since
                ) { $0.parameters.figureAge }, "\(what)")
                let dates: [Date] = life.entries.map(\.date)
                // (An entry begins at a tenth of a second, and one ten thousandth before a tenth counts as that tenth.)
                #expect((dates.first ?? .distantFuture) < now.addingTimeInterval(0.001), "\(what): \(dates)")
                #expect(zip(dates, dates.dropFirst()).allSatisfy { $0 < $1 }, "\(what): \(dates)")
                #expect(life.reload > now, "\(what)")
                #expect(life.entries.allSatisfy { $0.minute.isWithinBudget } && texts(life) <= 2_000, "\(what): \(texts(life)) texts")
                #expect(try filmed(life, from: now) >= 2, "\(what): he stands still")
                record = dice.next(5) == 0 ? nil : life.record
                now = [now.addingTimeInterval(1.2), now.addingTimeInterval(300), life.reload, life.reload.addingTimeInterval(4_000)][dice.next(4)]
            }
        }
    }
}
