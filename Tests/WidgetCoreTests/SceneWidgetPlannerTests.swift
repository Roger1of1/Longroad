import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// 快照 → 组件时间线（阶段 3 计划 Task 14 测试清单的条目三条 + Task 8 留下的锚点坑）。
@Suite("组件时间线")
struct SceneWidgetPlannerTests {

    private func plan(
        _ snapshot: SceneSnapshot,
        focus: SceneWidgetFocus? = nil,
        flag: Date? = nil,
        now: Date = Fixture.at(hour: 10.1)
    ) -> SceneWidgetTimeline {
        SceneWidgetPlanner.timeline(snapshot: snapshot, focus: focus, ageLineFlagUntil: flag, now: now, calendar: Fixture.calendar)
    }

    // MARK: - 有效期

    @Test("有效期终点：生成之后第一个当地 04:00（白天生成 → 次日 04:00；午夜后生成 → 当天 04:00；恰在 04:00 → 次日）")
    func horizon() {
        let calendar = Fixture.calendar
        #expect(SceneWidgetPlanner.horizon(after: Fixture.at(hour: 10), calendar: calendar) == Fixture.at(day: 1, hour: 4))
        #expect(SceneWidgetPlanner.horizon(after: Fixture.at(hour: 23.9), calendar: calendar) == Fixture.at(day: 1, hour: 4))
        #expect(SceneWidgetPlanner.horizon(after: Fixture.at(day: 1, hour: 1), calendar: calendar) == Fixture.at(day: 1, hour: 4))
        #expect(SceneWidgetPlanner.horizon(after: Fixture.at(hour: 4), calendar: calendar) == Fixture.at(day: 1, hour: 4))
    }

    @Test("条目从 now 到次日 04:00 且末条策略 atEnd：首条是现在，末条是 04:00 的过期占位，中间是天气转换 and the evening's light")
    func entriesSpanNowToHorizonWithAtEnd() {
        let now = Fixture.at(hour: 10.1)
        let snapshot = Fixture.snapshot(weather: [
            WeatherTransition(at: Fixture.at(hour: 12), weather: .cloudy),
            WeatherTransition(at: Fixture.at(hour: 15), weather: .rain),
        ])

        let timeline = plan(snapshot, now: now)

        #expect(timeline.policy == .atEnd)
        #expect(timeline.entries.first?.date == now)
        #expect(timeline.entries.last?.date == Fixture.at(day: 1, hour: 4))
        #expect(timeline.entries.last?.placeholder == .stale)
        #expect(
            timeline.entries.map(\.date)
                == [now, Fixture.at(hour: 12), Fixture.at(hour: 15)] + Fixture.eveningLight() + [Fixture.at(day: 1, hour: 4)]
        )
        #expect(timeline.entries.prefix(3).map(\.parameters.weather) == [.clear, .cloudy, .rain])
        #expect(timeline.entries.dropFirst(3).dropLast().allSatisfy { $0.parameters.weather == .rain }, "the light keeps the weather")
        #expect(timeline.entries.dropLast().allSatisfy { $0.placeholder == nil })
    }

    @Test("20:00 晚间条目被去重时组件自补 04:00 锚点：末条不停在「现在」，.atEnd 不会立刻循环")
    func eveningEntryDedupedStillAnchorsAtHorizon() {
        let timeline = plan(Fixture.snapshot())

        // The expander drops the 20:00 entry that equals the one before; the evening's light (D-UI-17) has its own entries,
        // 20:00 among them, and the anchor is at 04:00.
        #expect(timeline.entries.map(\.date) == [Fixture.at(hour: 10.1)] + Fixture.eveningLight() + [Fixture.at(day: 1, hour: 4)])
        #expect(timeline.entries.dropLast().allSatisfy { $0.parameters == timeline.entries[0].parameters })
        #expect(timeline.entries.last?.placeholder == .stale)
        #expect(timeline.policy == .atEnd)
    }

    @Test("午夜后生成的快照当天 04:00 就过期")
    func afterMidnightSnapshotExpiresSameMorning() {
        let snapshot = Fixture.snapshot(generatedAt: Fixture.at(day: 1, hour: 1), eveningEntryAt: nil)
        let timeline = plan(snapshot, now: Fixture.at(day: 1, hour: 1.5))
        #expect(timeline.entries.last?.date == Fixture.at(day: 1, hour: 4))
        #expect(timeline.entries.map(\.date) == [Fixture.at(day: 1, hour: 1.5), Fixture.at(day: 1, hour: 4)], "night: no light")
    }

    // MARK: - The light (D-UI-17)

    @Test("The light's entries: the twilights' half hours only, none by day; identical neighbours by day are still one entry")
    func lightMomentsOnlyInTheTwilights() {
        let calendar = Fixture.calendar
        #expect(SceneDaylight.moments(after: Fixture.at(hour: 8), before: Fixture.at(hour: 16.4), calendar: calendar).isEmpty)
        #expect(SceneDaylight.moments(after: Fixture.at(hour: 10.1), before: Fixture.at(day: 1, hour: 4), calendar: calendar)
            == Fixture.eveningLight())
        let morning = SceneDaylight.moments(
            after: Fixture.at(day: 1, hour: 4), before: Fixture.at(day: 1, hour: 12), calendar: calendar
        )
        #expect(morning == Fixture.morningLight(day: 1))

        // A weather change inside the evening keeps its own time; the light's entries around it stay.
        let snapshot = Fixture.snapshot(weather: [WeatherTransition(at: Fixture.at(hour: 18.25), weather: .cloudy)])
        let dates = plan(snapshot).entries.map(\.date)
        let expected: [Date] = ([Fixture.at(hour: 10.1), Fixture.at(hour: 18.25)] + Fixture.eveningLight()).sorted()
        #expect(dates == expected + [Fixture.at(day: 1, hour: 4)])
    }

    @Test("The light's entries fill only the room left under the cap with the anchor, the earliest first")
    func lightMomentsRespectTheCap() {
        let max = SceneConstants.Scene.Timeline.maxEntries
        let busy = (0..<(max - 3)).map { Fixture.at(hour: 10.2 + Double($0) * 0.1) }
        let times = SceneWidgetPlanner.withLightMoments(
            busy, now: Fixture.at(hour: 10.1), horizon: Fixture.at(day: 1, hour: 4), calendar: Fixture.calendar
        )
        #expect(times.count == max - 1, "room for the anchor")
        #expect(Array(times.suffix(2)) == Array(Fixture.eveningLight().prefix(2)))

        let full = (0..<(max - 1)).map { Fixture.at(hour: 10.2 + Double($0) * 0.1) }
        #expect(SceneWidgetPlanner.withLightMoments(
            full, now: Fixture.at(hour: 10.1), horizon: Fixture.at(day: 1, hour: 4), calendar: Fixture.calendar
        ) == full)
    }

    @Test("过了有效期只给一条过期占位、不自己再要（等 app 写今天的快照）")
    func staleSnapshotGivesPlaceholderOnly() {
        let now = Fixture.at(day: 1, hour: 5)
        let timeline = plan(Fixture.snapshot(), now: now)

        #expect(timeline.policy == .never)
        #expect(timeline.entries.count == 1)
        let entry = timeline.entries[0]
        #expect(entry.date == now)
        #expect(entry.placeholder == .stale)
        #expect(entry.parameters == SceneWidgetPlaceholder.parameters, "画的是线稿，不是昨天的画")
        #expect(entry.showsFocusButton, "过期时库仍可读，按钮保留")
        #expect(!entry.allowsAgeLineTap)
    }

    @Test("what the snapshot knows of the person's own hours goes with every timeline made of it, also once its picture has expired: he sleeps and gets up by them (2 January 2027)")
    func thePersonsHours() {
        // (From half an hour before the usual bedtime a person who sits rests.)
        let rests = PostureInterval(start: Fixture.at(hour: 22.25), end: Fixture.at(hour: 28), posture: .resting, positionDelta: 0)
        let snapshot = SceneSnapshot(
            base: FilmStory.picture(age: .old).parameters, generatedAt: Fixture.at(hour: 10), weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: nil, basePostureTimeline: [rests], figureAgeSetAt: Fixture.at(hour: 7.2), lastNightUntil: Fixture.at(hour: 26.75)
        )
        let person = SceneWidgetPersonDay(bedtime: Fixture.at(hour: 22.75), settledAt: Fixture.at(hour: 7.2), wokeAt: Fixture.at(hour: 6.75))
        for hour in [10.1, 23, 28.5, 40] {
            let timeline = plan(snapshot, now: Fixture.at(hour: hour))
            #expect(timeline.person == person && timeline.entries.last?.placeholder == .stale, "\(hour)")
            let trial = EntitlementAccess.trial(endsAt: Fixture.at(hour: 41))
            let shown: SceneWidgetTimeline = timeline.withFreshPicture(nil).alone(calendar: Fixture.calendar).capped(by: trial)
            #expect(shown.person == person, "\(hour)")
        }
        #expect(plan(Fixture.snapshot()).person == SceneWidgetPersonDay())
        // Until when the body recovers, where it does.
        for recovering in [true, false] {
            let after = SceneSnapshot(
                base: FilmStory.picture(.resting, recovering: recovering).parameters, generatedAt: Fixture.at(hour: 10), weatherTimeline: [], postureTimeline: [],
                eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil, recoveringUntil: Fixture.at(hour: 10.75)
            )
            #expect(plan(after, now: Fixture.at(hour: 10.1)).person.recoversUntil == (recovering ? Fixture.at(hour: 10.75) : nil))
        }
        // When the energy drops: out of one predicted band into a deeper one with little of it.
        func drops(_ reports: [(value: Int, hour: Double)], _ bands: [(hour: Double, band: SpiritBand)], ceiling: SpiritBand? = nil) -> [Double] {
            let said: [CurrentEnergyReport] = reports.map { value, hour in
                let at: Date = Fixture.at(hour: hour)
                return CurrentEnergyReport(value: value, observedAt: at, availableAt: at, surface: "app", questionVersion: 1, recordID: "\(hour)")
            }
            let predicted: [SpiritTransition] = bands.map { SpiritTransition(at: Fixture.at(hour: $0.hour), band: $0.band) }
            let inputs = CurrentEnergyInputs(reports: said, knownSleepStarts: [], horizon: Fixture.at(hour: 28), predicted: predicted, ceiling: ceiling)
            let snapshot = SceneSnapshot(
                base: FilmStory.picture().parameters, generatedAt: Fixture.at(hour: 13), weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
                ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: inputs
            )
            return plan(snapshot, now: Fixture.at(hour: 13.1)).person.drops.map { $0.timeIntervalSince(Fixture.day0) / 3_600 }
        }
        let day: [(hour: Double, band: SpiritBand)] = [(7, .high), (11, .steady), (14, .low), (16, .steady), (19, .low), (21, .drained), (22, .low)]
        #expect(drops([], day) == [14, 19, 21] && drops([], day, ceiling: .steady) == [14, 19, 21] && drops([], [(7, .low), (9, .high)]) == [])
        // Not while an answer of the owner's counts, which is three hours, nor when it runs out.
        #expect(drops([(4, 12.5)], day) == [19, 21] && drops([(4, 11.5)], day) == [19, 21] && drops([(4, 11)], day) == [19, 21])
        #expect(drops([(4, 10.9)], day) == [14, 19, 21].filter { $0 > 13.9 } && drops([(1, 18)], day) == [14])
    }

    @Test("过期且会话进行中：按钮显示结束，兜底时刻再补一条换回开始")
    func staleWithActiveFocusFlipsAtTimeout() {
        let focus = SceneWidgetFocus(kind: .reading, start: Fixture.at(day: 1, hour: 4.5))
        let timeline = SceneWidgetPlanner.staleTimeline(focus: focus, now: Fixture.at(day: 1, hour: 5))

        #expect(timeline.entries.map(\.focusActive) == [true, false])
        #expect(timeline.entries.map(\.date) == [Fixture.at(day: 1, hour: 5), focus.timeoutDate])
        #expect(timeline.policy == .never)
    }

    @Test("条目封顶时不补锚点：末条就是展开到的最后时刻，.atEnd 在那之后续上")
    func cappedExpansionHasNoAnchor() {
        let transitions = (0..<120).map { index in
            WeatherTransition(at: Fixture.at(hour: 10.5 + Double(index) * 0.1), weather: index.isMultiple(of: 2) ? .cloudy : .clear)
        }
        let timeline = plan(Fixture.snapshot(weather: transitions))

        #expect(timeline.entries.count == SceneConstants.Scene.Timeline.maxEntries)
        #expect(timeline.entries.last?.placeholder == nil)
        #expect(timeline.policy == .atEnd)
    }

    // MARK: - 会话

    @Test("会话中条目带会话且姿态按时刻表切换：读 → 走 → 读，走动段带计时与位移，兜底时刻按钮换回开始")
    func sessionEntriesFollowPostureTimeline() throws {
        let start = Fixture.at(hour: 10)
        let snapshot = Fixture.snapshot(base: Fixture.base(posture: .reading), generatedAt: start, postures: Fixture.readingPostures(from: start))
        let focus = SceneWidgetFocus(kind: .reading, start: start)

        let timeline = plan(snapshot, focus: focus, now: Fixture.minutes(5, after: start))
        let byDate = Dictionary(timeline.entries.map { ($0.date, $0) }, uniquingKeysWith: { first, _ in first })

        let reading = try #require(timeline.entries.first)
        #expect(reading.parameters.posture == .reading)
        #expect(reading.focusActive)
        #expect(reading.focusTimer?.kind == .reading)
        #expect(reading.focusTimer?.countsDown == true)

        let walking = try #require(byDate[Fixture.minutes(40, after: start)])
        #expect(walking.parameters.posture == .walking)
        #expect(walking.focusActive)
        #expect(walking.focusTimer?.kind == .walking)
        #expect(walking.focusTimer?.travel != nil, "走动段带小人位移")

        let backToReading = try #require(byDate[Fixture.minutes(45, after: start)])
        #expect(backToReading.parameters.posture == .reading)
        #expect(backToReading.parameters.position > reading.parameters.position, "走完一段，小人停在更高处")

        let afterTimeout = try #require(byDate[focus.timeoutDate])
        #expect(!afterTimeout.focusActive, "兜底时刻按钮换回开始")
        #expect(afterTimeout.parameters.posture == .standing, "会话时刻表走完之后站着（与 Live Activity 收尾一致）")
        #expect(afterTimeout.focusTimer == nil)
        #expect(timeline.entries.filter { $0.date < focus.timeoutDate }.allSatisfy { $0.focusActive })
    }

    /// 25 December 2026, D-UI-25: beside "End focus" the painted widget advised a walk.
    @Test("The painted widget's caption is the session's while one runs, whole on both sizes in both languages, and the day's sentence after it")
    func theSessionsCaption() throws {
        let start = Fixture.at(hour: 10)
        let base = Fixture.base(subtitle: "Take a 25-min walk", advice: .walk(minutes: 25), posture: .reading)
        let snapshot = Fixture.snapshot(base: base, generatedAt: start, postures: Fixture.readingPostures(from: start))
        let focus = SceneWidgetFocus(kind: .reading, start: start)
        let timeline = plan(snapshot, focus: focus, now: Fixture.minutes(5, after: start))
        func caption(_ minutes: Double, _ language: CopyLanguage = .en) throws -> SceneWidgetCaption? {
            let entry = try #require(timeline.entries.last { $0.date <= Fixture.minutes(minutes, after: start) })
            let small: SceneWidgetCaption? = entry.caption(
                maxSubtitleCharacters: SceneConstants.Scene.Subtitle.maxSmall(language), calendar: Fixture.calendar, language: language
            )
            let medium: SceneWidgetCaption? = entry.caption(
                maxSubtitleCharacters: SceneConstants.Scene.Subtitle.maxMedium(language), calendar: Fixture.calendar, language: language
            )
            #expect(small == medium, "\(minutes): nothing cut")
            return small
        }
        #expect(try caption(5) == .subtitle("Focus until 10:40 AM"))
        #expect(try caption(5, .zhHans) == .subtitle("专注到 10:40"))
        #expect(try caption(40) == .subtitle("Walk until 10:45 AM"))
        #expect(try caption(40, .zhHans) == .subtitle("走到 10:45"))
        #expect(try caption(180) == .subtitle("Take a 25-min walk"))
    }

    @Test("快照里没有会话时刻表（写快照失败）时，兜底时刻仍补一条让按钮换回开始")
    func timeoutInsertedWhenSnapshotHasNoSession() throws {
        let focus = SceneWidgetFocus(kind: .exercise, start: Fixture.at(hour: 10))
        let timeline = plan(Fixture.snapshot(), focus: focus)

        let flip = try #require(timeline.entries.first { $0.date == focus.timeoutDate })
        #expect(!flip.focusActive)
        #expect(timeline.entries.first?.focusActive == true)
        #expect(focus.timeoutDate == Fixture.at(hour: 14), "运动会话 4 小时兜底")
    }

    // MARK: - 年龄行

    @Test("年龄行条目 3 秒后收回：现在一条显示、3 秒后一条收回")
    func ageLineRetractsAfterThreeSeconds() throws {
        let now = Fixture.at(hour: 10.1)
        let timeline = plan(Fixture.snapshot(), flag: now.addingTimeInterval(SceneConstants.Scene.ageLineDuration), now: now)

        #expect(timeline.entries.count == 3 + Fixture.eveningLight().count, "now, 3 s later, the evening's light, the anchor")
        #expect(timeline.entries[0].date == now)
        #expect(timeline.entries[0].showsAgeLine)
        #expect(timeline.entries[0].caption(maxSubtitleCharacters: 12, language: .zhHans) == .ageLine("比实际 −3 岁 (35–39)"))
        #expect(timeline.entries[1].date == now.addingTimeInterval(3))
        #expect(!timeline.entries[1].showsAgeLine)
        #expect(timeline.entries[1].caption(maxSubtitleCharacters: 12, language: .zhHans) == nil)
    }

    @Test("年龄行文案为空不出；已过去的标志忽略；快照里的与标志取较晚者")
    func ageLineMerging() {
        let now = Fixture.at(hour: 10.1)
        let empty = plan(Fixture.snapshot(base: Fixture.base(ageLine: "")), flag: now.addingTimeInterval(3), now: now)
        #expect(empty.entries.allSatisfy { !$0.showsAgeLine })
        #expect(!empty.entries[0].allowsAgeLineTap)

        let past = plan(Fixture.snapshot(), flag: now.addingTimeInterval(-1), now: now)
        #expect(past.entries.allSatisfy { !$0.showsAgeLine })

        let later = now.addingTimeInterval(5)
        let merged = plan(Fixture.snapshot(ageLineUntil: now.addingTimeInterval(2)), flag: later, now: now)
        #expect(merged.entries.first { !$0.showsAgeLine }?.date == later)
        #expect(SceneWidgetPlanner.mergedAgeLineUntil(nil, flag: nil, now: now) == nil)
    }

    @Test("校准中：年龄行文案「校准中」照样出（规格 10.2）")
    func calibratingAgeLine() {
        let now = Fixture.at(hour: 10.1)
        let timeline = plan(Fixture.snapshot(base: Fixture.base(ageLine: "校准中")), flag: now.addingTimeInterval(3), now: now)
        #expect(timeline.entries[0].caption(maxSubtitleCharacters: 12, language: .zhHans) == .ageLine("校准中"))
    }

    @Test("LP4 Step C: the widget changes the spirit on time with the app asleep (an answer's end, a predicted change), with the age line hidden too; placeholders are not assessed")
    func spiritChangesOnTime() {
        let report = CurrentEnergyReport(
            value: 5, observedAt: Fixture.at(hour: 9.5), availableAt: Fixture.at(hour: 9.5), surface: "app", questionVersion: 1,
            recordID: "r1"
        )
        let inputs = CurrentEnergyInputs(
            reports: [report], knownSleepStarts: [], horizon: Fixture.at(day: 1, hour: 4),
            predicted: [SpiritTransition(at: Fixture.at(hour: 7), band: .steady), SpiritTransition(at: Fixture.at(hour: 18), band: .low)]
        )
        let drawn = inputs.drawnReading(at: Fixture.at(hour: 10))
        let plain = Fixture.base()
        let base = SceneParameters(
            slopeTier: plain.slopeTier, position: plain.position, projectedPosition: plain.projectedPosition, weather: plain.weather,
            body: plain.body, spirit: drawn.spirit, posture: plain.posture, keyframePhase: plain.keyframePhase, sketch: plain.sketch,
            figureOpacity: plain.figureOpacity, subtitle: plain.subtitle, ageLine: plain.ageLine, sceneVersion: plain.sceneVersion,
            spiritReading: drawn
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: Fixture.at(hour: 10), weatherTimeline: [], postureTimeline: [], eveningEntryAt: Fixture.at(hour: 20),
            ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: inputs
        )
        for hides in [false, true] {
            let timeline = SceneWidgetPlanner.timeline(
                snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, hidesAgeLine: hides, now: Fixture.at(hour: 10.1),
                calendar: Fixture.calendar
            )
            let spiritAt: (Double) -> SpiritBand? = { hour in
                timeline.entries.last { $0.date <= Fixture.at(hour: hour) }?.parameters.spiritReading?.band
            }
            #expect(timeline.entries.contains { $0.date == Fixture.at(hour: 12.5) }, "the answer's end, \(hides)")
            #expect(timeline.entries.contains { $0.date == Fixture.at(hour: 18) }, "the predicted change, \(hides)")
            #expect(spiritAt(11) == .high && spiritAt(13) == .steady && spiritAt(19) == .low, "\(hides)")
            #expect(timeline.entries.first { $0.date == Fixture.at(hour: 12.5) }?.parameters.spirit == SpiritBand.steady.spirit)
        }
        #expect(SceneWidgetPlaceholder.parameters.spiritReading == .notAssessed)
    }

    @Test("The daily age (SceneEngine 3.12.0): every planned entry carries the snapshot's age, with the age line hidden too; placeholders none, the 04:00 anchor too")
    func plannerCarriesTheDaysAge() {
        let plain = Fixture.base()
        let base = SceneParameters(
            slopeTier: plain.slopeTier, position: plain.position, projectedPosition: plain.projectedPosition, weather: plain.weather,
            body: plain.body, spirit: plain.spirit, posture: plain.posture, keyframePhase: plain.keyframePhase, sketch: plain.sketch,
            figureOpacity: plain.figureOpacity, subtitle: plain.subtitle, ageLine: plain.ageLine, sceneVersion: plain.sceneVersion,
            spiritReading: plain.spiritReading, figureAge: .old, figureAgeCause: .lateBedtime,
            readout: DayReadout(night: NightHours(asleepHours: 5.8, usualHours: 7.6), isAgeRepeated: true)
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: Fixture.at(hour: 10), weatherTimeline: [WeatherTransition(at: Fixture.at(hour: 13), weather: .cloudy)],
            postureTimeline: Fixture.readingPostures(from: Fixture.at(hour: 11)), eveningEntryAt: Fixture.at(hour: 20), ageLineUntil: nil,
            eveningSubtitle: nil
        )
        for hides in [false, true] {
            let timeline = SceneWidgetPlanner.timeline(
                snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, hidesAgeLine: hides, now: Fixture.at(hour: 10.1),
                calendar: Fixture.calendar
            )
            // The planned entries draw the day's age; the anchor at the horizon is the stale placeholder's line art, which draws
            // none (it is not this snapshot's picture any more).
            let planned: [SceneWidgetEntry] = timeline.entries.filter { $0.placeholder == nil }
            #expect(planned.count > 1, "\(hides)")
            #expect(planned.allSatisfy { $0.parameters.figureAge == .old }, "\(hides)")
            // Its reason with it, and the day's numbers (3.15.0): what the widget's line says.
            #expect(planned.allSatisfy { $0.parameters.figureAgeCause == .lateBedtime }, "\(hides)")
            #expect(planned.allSatisfy { $0.parameters.readout == base.readout && $0.parameters.readout != nil }, "\(hides)")
            #expect(timeline.entries.last?.placeholder == .stale && timeline.entries.last?.parameters.figureAge == nil, "\(hides)")
            #expect(planned.count == timeline.entries.count - 1, "only the anchor is a placeholder, \(hides)")
        }
        #expect(SceneWidgetPlaceholder.parameters.figureAge == nil && SceneWidgetPlaceholder.parameters.figureAgeCause == nil)
        #expect(SceneWidgetEntry.gallery(at: Fixture.at(hour: 10)).parameters.figureAge == nil)
    }

    @Test("Without an age of today every planned entry carries who he was last, with the age line hidden too (SceneEngine 3.16.0)")
    func plannerCarriesWhoHeWasLast() {
        let plain = Fixture.base()
        let base = SceneParameters(
            slopeTier: plain.slopeTier, position: plain.position, projectedPosition: plain.projectedPosition, weather: plain.weather,
            body: plain.body, spirit: plain.spirit, posture: plain.posture, keyframePhase: plain.keyframePhase, sketch: plain.sketch,
            figureOpacity: plain.figureOpacity, subtitle: plain.subtitle, ageLine: plain.ageLine, sceneVersion: plain.sceneVersion,
            spiritReading: plain.spiritReading, lastFigureAge: .old
        )
        let snapshot = SceneSnapshot(
            base: base, generatedAt: Fixture.at(hour: 10), weatherTimeline: [WeatherTransition(at: Fixture.at(hour: 13), weather: .cloudy)],
            postureTimeline: Fixture.readingPostures(from: Fixture.at(hour: 11)), eveningEntryAt: Fixture.at(hour: 20), ageLineUntil: nil,
            eveningSubtitle: nil
        )
        for hides in [false, true] {
            let timeline = SceneWidgetPlanner.timeline(
                snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, hidesAgeLine: hides, now: Fixture.at(hour: 10.1),
                calendar: Fixture.calendar
            )
            let planned: [SceneWidgetEntry] = timeline.entries.filter { $0.placeholder == nil }
            #expect(planned.count > 1 && planned.allSatisfy { $0.parameters.figureAge == nil }, "\(hides)")
            #expect(planned.allSatisfy { $0.parameters.drawnFigureAge == .old }, "\(hides)")
        }
    }

    @Test("同一快照两次展开逐条相同（确定性）")
    func deterministic() {
        let snapshot = Fixture.snapshot(
            weather: [WeatherTransition(at: Fixture.at(hour: 13), weather: .cloudy)],
            postures: Fixture.readingPostures(from: Fixture.at(hour: 10))
        )
        let focus = SceneWidgetFocus(kind: .reading, start: Fixture.at(hour: 10))
        #expect(plan(snapshot, focus: focus) == plan(snapshot, focus: focus))
    }
}
