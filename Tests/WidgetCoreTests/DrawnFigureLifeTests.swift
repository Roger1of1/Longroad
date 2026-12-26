import Foundation
import SceneEngine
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
        at date: Date = Fixture.at(hour: 10)
    ) -> SceneWidgetEntry {
        let parameters = SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: spirit.spirit, posture: posture,
            keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "Take a 25-min walk", ageLine: "", sceneVersion: SceneEngine.version,
            figureAge: age, recovering: recovering
        )
        return SceneWidgetEntry(
            date: date, parameters: parameters, showsAgeLine: false, focusActive: focusActive, focusTimer: nil, placeholder: nil
        ).pictured
    }

    private func life(
        _ entries: [SceneWidgetEntry], now: Date, bedtime: Date? = nil, settledAt: Date? = nil, record: DrawnFigureRecord? = nil,
        touch: WidgetTouch? = nil, choice: DrawnFigureLife.Choice = DrawnFigureLife.Choice()
    ) throws -> DrawnFigureLife {
        let timeline = SceneWidgetTimeline(entries: entries, policy: .atEnd, bedtime: bedtime, settledAt: settledAt)
        return try #require(DrawnFigureLife(
            timeline, clips: Self.clips, calendar: Fixture.calendar, language: .en, now: now, build: "1", record: record, touch: touch, choice: choice
        ) { $0.parameters.figureAge })
    }

    private func posture(_ life: DrawnFigureLife, at date: Date) -> DrawnFigurePosture? {
        life.entries.last { $0.date <= date }?.minute.posture(at: DrawnFigureMinute.tenths(at: date))
    }

    @Test("a day's timeline: at most twelve entries, asked again within two hours, each new day of UTC with an entry of its own, and he waits for tomorrow if nobody asks")
    func aDay() throws {
        for hour in stride(from: 0.0, to: 24, by: 0.7) {
            let now: Date = Fixture.at(day: 1, hour: hour)
            let ends: Date = SceneWidgetPlanner.horizon(after: now, calendar: Fixture.calendar)
            let life = try life([picture(at: Fixture.at(hour: 5)), .placeholder(.stale, at: ends)], now: now)
            // Beside them the second in which a cold start stands still: no timer runs in it.
            let moving: Int = life.entries.count { $0.holds == nil }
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

    @Test("what the day has him do: walking, in the evening he sits, from bedtime on he sleeps, and with the new picture he is up")
    func hisDay() throws {
        let ends: Date = Fixture.at(day: 1, hour: 4)
        let day: [SceneWidgetEntry] = [picture(at: Fixture.at(hour: 6)), .placeholder(.stale, at: ends)]
        func at(_ hour: Double, bedtime: Date? = nil, settledAt: Date? = nil) throws -> DrawnFigurePosture? {
            let date: Date = Fixture.at(hour: hour)
            return try posture(life(day, now: date, bedtime: bedtime, settledAt: settledAt), at: date)
        }
        let hours: [DrawnFigurePosture?] = try [at(12), at(19.9), at(20.5), at(23.5), at(27)]
        #expect(hours == [.walk, .walk, .seat, .sleep, .sleep])
        #expect(try at(28.5) == .sleep, "the picture that waits is his night's until six")
        #expect(try at(30.5) == .seat, "then he waits by the road")
        // The usual bedtime where it is known, the evening's of every day.
        let late: Date = Fixture.at(hour: 24.75)
        let nights: [DrawnFigurePosture?] = try [at(23.5, bedtime: late), at(24.9, bedtime: late)]
        #expect(nights == [.seat, .sleep])
        #expect(try at(22.2, bedtime: Fixture.at(hour: 22)) == .sleep)
        let morning: [SceneWidgetEntry] = [picture(at: Fixture.at(day: 1, hour: 5.2))]
        let up = try life(morning, now: Fixture.at(day: 1, hour: 5.4), bedtime: Fixture.at(day: 1, hour: 23), settledAt: Fixture.at(day: 1, hour: 5.1))
        #expect(posture(up, at: Fixture.at(day: 1, hour: 5.4)) == .seat)
        let still = try life(morning, now: Fixture.at(day: 1, hour: 5.4), bedtime: Fixture.at(day: 1, hour: 23), settledAt: Fixture.at(hour: 7))
        #expect(posture(still, at: Fixture.at(day: 1, hour: 5.4)) == .sleep, "a picture made in the night is not the morning's")
    }

    @Test("what the picture says he does: his breath after a workout, a run in one, a tired day on his feet; where a posture is not drawn for his age, the next true one")
    func moods() {
        func mood(_ entry: SceneWidgetEntry, _ age: FigureAgeLevel, evening: Bool = false, asleep: Bool = false) -> DrawnFigureMood {
            DrawnFigureMood(entry, age: age, isEvening: evening, isAsleep: asleep, clips: Self.clips)
        }
        #expect(mood(picture(.standing), .middle) == DrawnFigureMood(age: .middle, posture: .walk))
        #expect(mood(picture(.standing, spirit: .low), .middle) == DrawnFigureMood(age: .middle, posture: .stand, isTired: true))
        #expect(mood(picture(.resting), .old) == DrawnFigureMood(age: .old, posture: .seat))
        #expect(mood(picture(.standing, recovering: true), .child).posture == .knees)
        #expect(mood(picture(.standing, recovering: true), .middle).posture == .stand)
        #expect(mood(picture(.running), .child).posture == .run && mood(picture(.running), .old).posture == .walk)
        #expect(mood(picture(.reading, focusActive: true), .middle, asleep: true).posture == .seat, "a session is awake")
        #expect(mood(picture(.walking, focusActive: true), .middle, evening: true).posture == .walk)
        #expect(mood(.placeholder(.noScene, at: Fixture.at(hour: 9)), .middle) == DrawnFigureMood(age: .middle, posture: .seat))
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
        let shown: DrawnFigureMinute = try #require(before.entries.last { $0.date <= asked }).minute
        #expect(first.minute.due(at: tenth).pack == shown.due(at: tenth).pack && first.minute.due(at: tenth).picture == shown.due(at: tenth).picture)
        // Two seconds later the app writes: the same minute goes on.
        let again = try life(day, now: asked.addingTimeInterval(2), record: answered.record, touch: touch)
        #expect(again.entries.first?.minute == first.minute)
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

    @Test("touches in a row: within a minute of the last one they count on, after a minute of peace they begin again; each widget its own")
    func theRow() throws {
        let start: Date = Fixture.at(hour: 9)
        func after(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }
        let one = WidgetTouch.after(nil, at: start, peace: 60)
        let two = WidgetTouch.after(one, at: after(59), peace: 60)
        #expect(one.row == 1 && two == WidgetTouch(at: after(59), row: 2))
        #expect(WidgetTouch.after(two, at: after(119), peace: 60).row == 1 && WidgetTouch.after(two, at: start, peace: 60).row == 1)
        let name = "DrawnFigureLifeTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        WidgetTouch.touch(widget: "small", at: start, peace: 60, in: defaults)
        WidgetTouch.touch(widget: "small", at: after(3), peace: 60, in: defaults)
        WidgetTouch.touch(widget: "medium", at: after(4), peace: 60, in: defaults)
        #expect(WidgetTouch.stored(widget: "small", in: defaults) == WidgetTouch(at: after(3), row: 2))
        #expect(WidgetTouch.stored(widget: "medium", in: defaults)?.row == 1 && WidgetTouch.stored(widget: "large", in: defaults) == nil)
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

    @Test("a cold start: he stands for a second in the picture he then goes on from; a widget that moved within the day goes on at once")
    func aColdStart() throws {
        let now: Date = Fixture.at(hour: 12).addingTimeInterval(0.37)
        let day: [SceneWidgetEntry] = [picture(at: Fixture.at(hour: 6))]
        let cold = try life(day, now: now)
        let still = try #require(cold.entries.first)
        let moving = try #require(cold.entries.dropFirst().first)
        #expect(moving.date.timeIntervalSince(now) >= 0.9 && moving.date.timeIntervalSince(now) <= 1.1 && moving.holds == nil)
        #expect(still.holds == DrawnFigureMinute.tenth(at: moving.date) && still.minute == moving.minute)
        #expect(cold.entries.dropFirst().allSatisfy { $0.holds == nil })
        let warm = try life(day, now: now.addingTimeInterval(600), record: cold.record)
        #expect(warm.entries.allSatisfy { $0.holds == nil }, "nothing stands still where he already moves")
        let other = DrawnFigureRecord(build: "0", at: cold.record.at, parts: [], answered: nil)
        #expect(try life(day, now: now, record: other).entries.first?.holds != nil, "a new build begins as a new widget does")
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
        }
        for unknown in ["", "middle", "middle.", "giant.walk", "off.sky", ".walk"] {
            #expect(DrawnFigureTesterPick(rawValue: unknown) == nil, "\(unknown)")
        }
        let gone: DrawnFigureTesterPick = try #require(DrawnFigureTesterPick(rawValue: "middle.dance"))
        #expect(gone.choice(in: Self.clips).mood == nil && !gone.leavesOut(.scenes))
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
