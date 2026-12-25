import Foundation
import SceneEngine
import VitalsCore

/// The words in the Home Screen widget's sky (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, sections
/// 3.8, 3.10 (h) and 3.12 (a)). Pure: what the widget says is read from one entry of its timeline and nothing else.
///
/// - **At rest** one line starts with the state, so that the sun reads as energy and not as the weather: "High energy: walk 25 min".
///   It changes where the picture changes, because the timeline has an entry there already. In the morning of a day that made him a
///   child or an old man for a known reason, the line is that reason: it is the first thing anyone asks about an old man on a phone.
/// - **A touch on him** gives an answer, each one a word of the picture beside what it means: the line that is not standing (why he
///   looks so, or the day's), what the hill is, what the sky is. Which one comes when is `WidgetTap`'s; `WidgetLine` puts both
///   together for the view.
///
/// One reading has one name and one set of states everywhere: energy is high, medium or low, recovery good, normal, low or very low,
/// as on Home and in Details. Something is said only where the picture has a reading of today for it.
public enum WidgetFacts {

    /// The part of the picture a line speaks for. The raw values are the names the link into the app carries
    /// (`WidgetCoreConstants.sceneURL(answering:)`).
    public enum Part: String, Sendable, CaseIterable {
        case person, recovery, energy
    }

    /// One line, in the widget's language.
    public struct Line: Sendable, Equatable {
        public let text: String
        /// The part it speaks for; nil: the day, which Home says in its headline.
        public let part: Part?
    }

    /// The words of one moment.
    public struct Words: Sendable, Equatable {
        /// The line that stands while nobody has touched him.
        public let resting: Line
        /// What the touches answer, in their order: never the line that stands already, and no line twice.
        public let answers: [Line]
    }

    /// The words of `parameters`' picture at `now`, the date of its entry.
    ///
    /// - `saysWhyFirst`: the morning's hours in which the line at rest is why he looks so (`whyLeadsUntil`). It is that only where the
    ///   reason is known, and never in place of a sentence about the system (a connection, a night still awaited).
    /// - `energyUntil`: when the energy drawn now ends today; nil: not before the day does.
    public static func words(
        _ parameters: SceneParameters, saysWhyFirst: Bool, energyUntil: Date?, at now: Date, calendar: Calendar, language: CopyLanguage
    ) -> Words {
        let day: Line = dayLine(parameters, energyUntil: energyUntil, at: now, calendar: calendar, language: language)
        let person: Person? = Person(parameters)
        let why: Line? = person.map { Line(text: $0.copy.text(language), part: .person) }
        let resting: Line
        let first: Line?
        if saysWhyFirst, let why, person?.isKnownReason == true, !isAboutTheSystem(parameters) {
            resting = why
            first = day
        } else {
            resting = day
            first = why
        }
        let recovery = Line(text: recoveryCopy(parameters).text(language), part: .recovery)
        let energy: Line? = Energy(parameters).map { Line(text: Reason.energy($0).text(language), part: .energy) }
        var answers: [Line] = []
        for line in [first, recovery, energy].compactMap({ $0 })
        where line.text != resting.text && !answers.contains(where: { $0.text == line.text }) {
            answers.append(line)
        }
        return Words(resting: resting, answers: answers)
    }

    /// Until when the line at rest says why he looks so, on a day whose age the morning's settlement set at `setAt`: 11:00, or two
    /// hours from the settlement where it came after 9:00. nil where there is no known reason to say.
    public static func whyLeadsUntil(_ parameters: SceneParameters, setAt: Date, calendar: Calendar) -> Date? {
        guard Person(parameters)?.isKnownReason == true else { return nil }
        let twoHours: Date = setAt.addingTimeInterval(2 * 3_600)
        guard let eleven = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: setAt) else { return twoHours }
        return max(eleven, twoHours)
    }

    /// The gallery's line: an ordinary good day's over the sample's picture, no one's data.
    public static func sample(_ language: CopyLanguage) -> String {
        Rest.highWalk.text(language, [Rest.minutes: "25"])
    }

    // MARK: - What the picture says

    /// Energy as the sky draws it: clear, cloudy or rain. nil: the sky is empty, no reading.
    enum Energy: CaseIterable {
        case high, medium, low

        init?(_ parameters: SceneParameters) {
            guard !parameters.sketch.contains(.emptySky), let weather = parameters.weather else { return nil }
            switch weather {
            case .clear: self = .high
            case .cloudy: self = .medium
            case .rain: self = .low
            }
        }
    }

    /// Recovery as the hill draws it: downhill, flat, uphill or steep. nil: the road is dashed, no reading.
    enum Recovery: CaseIterable {
        case good, normal, low, veryLow

        init?(_ parameters: SceneParameters) {
            guard !parameters.sketch.contains(.dashedGround) else { return nil }
            switch parameters.slopeTier {
            case .go: self = .good
            case .steady: self = .normal
            case .care: self = .low
            case .recover: self = .veryLow
            }
        }
    }

    /// Why he has today's age. The causes an age can have are those the app shows (`FigureAgeReadout.shownReason`); any other says the
    /// age alone. nil without an age today, and for a grown-up without a cause: that is body age turned off, a setting and not
    /// something the night did.
    private struct Person {
        let copy: LocalizedCopy
        /// A child or an old man for a reason the last nights or the day before gave.
        let isKnownReason: Bool

        init?(_ parameters: SceneParameters) {
            guard let level = parameters.figureAge else { return nil }
            let plain: LocalizedCopy
            let reason: LocalizedCopy?
            switch level {
            case .child:
                plain = Reason.child
                switch parameters.figureAgeCause {
                case .sleepLength: reason = Reason.childSlept
                case .nightHeart: reason = Reason.childNight
                case .movement: reason = Reason.childMoved
                case .lateBedtime, .usual, .strain, .unwell, .travel, nil: reason = nil
                }
            case .middle:
                guard let cause = parameters.figureAgeCause else { return nil }
                plain = cause == .travel ? Reason.travelling : Reason.usualSelf
                reason = nil
            case .old:
                plain = Reason.old
                switch parameters.figureAgeCause {
                case .sleepLength: reason = Reason.oldSlept
                case .nightHeart: reason = Reason.oldNight
                case .lateBedtime: reason = Reason.oldLate
                case .movement: reason = Reason.oldMoved
                case .strain: reason = Reason.oldStrain
                case .unwell: reason = Reason.unwell
                case .usual, .travel, nil: reason = nil
                }
            }
            copy = reason ?? plain
            isKnownReason = reason != nil
        }
    }

    private static func recoveryCopy(_ parameters: SceneParameters) -> LocalizedCopy {
        Recovery(parameters).map(Reason.recovery) ?? Reason.noRecovery
    }

    /// The day's sentence is no advice: a word about the connection, a night still awaited, an older day's words.
    private static func isAboutTheSystem(_ parameters: SceneParameters) -> Bool {
        parameters.advice == nil && !parameters.subtitle.isEmpty
    }

    // MARK: - The day's line

    /// The day's line, the first match of section 3.10 (h)'s table.
    ///
    /// Before the table: a sentence about the system is said as it is, as on Home. After it: a picture without a sky and without a
    /// sentence says what the hill says, or who he is today, or that the road has no reading; the line is never empty.
    private static func dayLine(
        _ parameters: SceneParameters, energyUntil: Date?, at now: Date, calendar: Calendar, language: CopyLanguage
    ) -> Line {
        func day(_ text: String) -> Line { Line(text: text, part: nil) }
        if isAboutTheSystem(parameters) { return day(parameters.subtitle) }
        if parameters.advice == .easyDay {
            switch Recovery(parameters) {
            case .low: return day(Rest.easyDayLowRecovery.text(language))
            case .veryLow: return day(Rest.easyDayVeryLowRecovery.text(language))
            case .good, .normal, nil: return day(Rest.easyDay.text(language))
            }
        }
        guard let energy = Energy(parameters) else {
            if !parameters.subtitle.isEmpty { return day(parameters.subtitle) }
            if Recovery(parameters) == nil, let person = Person(parameters) {
                return Line(text: person.copy.text(language), part: .person)
            }
            return Line(text: recoveryCopy(parameters).text(language), part: .recovery)
        }
        if let text = withAdvice(energy, parameters.advice, language: language) { return day(text) }
        if let energyUntil {
            let end: Date = quarterHour(energyUntil, after: now, calendar: calendar)
            return day(Rest.until(energy).text(language, [Rest.clock: clock(end, calendar: calendar, language: language)]))
        }
        if energy == .low, isEvening(now, calendar: calendar) { return day(Rest.lowThisEvening.text(language)) }
        return day(Rest.today(energy).text(language))
    }

    /// The energy and what it is good for; nil where the line says how long the energy lasts instead: a low that no bedtime answers,
    /// the sleep advice of a day that is not low, a day without advice.
    private static func withAdvice(_ energy: Energy, _ advice: DayAdvice?, language: CopyLanguage) -> String? {
        switch (energy, advice) {
        case (.low, .bedtime(let minuteOfDay)?):
            Rest.lowBedtime.text(language, [Rest.clock: ClockText.text(minuteOfDay: minuteOfDay, language: language)])
        case (.high, .walk(let minutes)?): Rest.highWalk.text(language, [Rest.minutes: String(minutes)])
        case (.medium, .walk(let minutes)?): Rest.mediumWalk.text(language, [Rest.minutes: String(minutes)])
        case (.high, .carryOn?): Rest.highCarryOn.text(language)
        case (.medium, .carryOn?): Rest.mediumCarryOn.text(language)
        case (.high, .outdoorCardio?): Rest.highOutdoors.text(language)
        case (.medium, .outdoorCardio?): Rest.mediumOutdoors.text(language)
        case (.low, _), (_, .bedtime?), (_, .earlierNight?), (_, .easyDay?), (_, nil): nil
        }
    }

    /// From five in the afternoon to the end of the day, which is 04:00 (`WidgetCoreConstants.horizonHour`).
    static func isEvening(_ date: Date, calendar: Calendar) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        return hour >= eveningHour || hour < WidgetCoreConstants.horizonHour
    }

    private static let eveningHour = 17

    /// `date` on the clock, written as the day's sentence writes its own ("In bed by 11 PM"), so one line never mixes two styles.
    private static func clock(_ date: Date, calendar: Calendar, language: CopyLanguage) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return ClockText.text(minuteOfDay: (parts.hour ?? 0) * 60 + (parts.minute ?? 0), language: language)
    }

    /// The nearest quarter hour, or the next one after `now` where the nearest is not later than it: when energy changes is an
    /// estimate, and a minute nobody knows is not said.
    static func quarterHour(_ date: Date, after now: Date, calendar: Calendar) -> Date {
        let quarter: TimeInterval = 900
        func moved(_ value: Date, _ rounding: (Double) -> Double) -> Date {
            let offset = TimeInterval(calendar.timeZone.secondsFromGMT(for: value))
            return Date(timeIntervalSince1970: rounding((value.timeIntervalSince1970 + offset) / quarter) * quarter - offset)
        }
        let nearest: Date = moved(date) { ($0 + 0.5).rounded(.down) }
        return nearest > now ? nearest : moved(now) { $0.rounded(.down) + 1 }
    }

    // MARK: - The words

    /// The control over him, for VoiceOver: a button that says why. Its value is the line that stands.
    public static let why = LocalizedCopy(en: "Why", zhHans: "原因")
    /// The small line under the one at rest until the widget has answered a few touches (`WidgetTap.teaches`).
    public static let tapHint = LocalizedCopy(en: "Tap for more", zhHans: "点一下看更多")
    /// What the widget is, in the add-widget gallery (section 3.8.4). With the build's still widget it does not move
    /// (`DrawnFigureMotionSwitch.buildIsStill`), and its sentence does not say so.
    public static let galleryDescription = LocalizedCopy(
        en: "Your recovery and energy in one moving picture. Tap for more.", zhHans: "恢复和精力，都在一幅会动的画里。点一下看更多。"
    )
    public static let stillGalleryDescription = LocalizedCopy(
        en: "Your recovery and energy in one picture. Tap for more.", zhHans: "恢复和精力，都在一幅画里。点一下看更多。"
    )

    /// The lines at rest (section 3.10 (h)'s table). English is written to stand on the small widget's 150 pt at 14 pt, the longest
    /// scaled a little (`WidgetWordsWidthTests`).
    enum Rest {
        static let minutes = "N"
        static let clock = "X"

        static let easyDay = LocalizedCopy(en: "Take it easy today", zhHans: "今天轻松点")
        static let easyDayLowRecovery = LocalizedCopy(en: "Low recovery: take it easy", zhHans: "恢复偏低，今天轻松点")
        static let easyDayVeryLowRecovery = LocalizedCopy(en: "Very low recovery: easy day", zhHans: "恢复很低，今天轻松点")

        static let highWalk = LocalizedCopy(en: "High energy: walk {N} min", zhHans: "精力充足，走 {N} 分钟")
        static let mediumWalk = LocalizedCopy(en: "Medium energy: walk {N} min", zhHans: "精力一般，走 {N} 分钟")
        static let highCarryOn = LocalizedCopy(en: "High energy: carry on", zhHans: "精力充足，照旧就好")
        static let mediumCarryOn = LocalizedCopy(en: "Medium energy: carry on", zhHans: "精力一般，照旧就好")
        static let highOutdoors = LocalizedCopy(en: "High energy: get outside", zhHans: "精力充足，出门动动")
        static let mediumOutdoors = LocalizedCopy(en: "Medium energy: get outside", zhHans: "精力一般，出门动动")
        static let lowBedtime = LocalizedCopy(en: "Low energy: bed by {X}", zhHans: "精力偏低，{X} 前睡")
        static let lowThisEvening = LocalizedCopy(en: "Low energy this evening", zhHans: "今晚精力偏低")

        static func until(_ energy: Energy) -> LocalizedCopy {
            switch energy {
            case .high: LocalizedCopy(en: "High energy until {X}", zhHans: "精力充足，到 {X}")
            case .medium: LocalizedCopy(en: "Medium energy until {X}", zhHans: "精力一般，到 {X}")
            case .low: LocalizedCopy(en: "Low energy until {X}", zhHans: "精力偏低，到 {X}")
            }
        }

        static func today(_ energy: Energy) -> LocalizedCopy {
            switch energy {
            case .high: LocalizedCopy(en: "High energy today", zhHans: "今天精力充足")
            case .medium: LocalizedCopy(en: "Medium energy today", zhHans: "今天精力一般")
            case .low: LocalizedCopy(en: "Low energy today", zhHans: "今天精力偏低")
            }
        }
    }

    /// The answers: why he looks so, cause first (section 3.12 (a)), and what the hill and the sky are (section 3.8.2's table).
    enum Reason {
        static let child = LocalizedCopy(en: "Like a kid today", zhHans: "今天像个小孩")
        static let childSlept = LocalizedCopy(en: "Slept more, so a kid today", zhHans: "昨晚睡得多，今天像小孩")
        static let childNight = LocalizedCopy(en: "Rested well, so a kid today", zhHans: "昨晚歇得好，今天像小孩")
        static let childMoved = LocalizedCopy(en: "Moved more, so a kid today", zhHans: "昨天动得多，今天像小孩")
        static let usualSelf = LocalizedCopy(en: "Your usual self today", zhHans: "今天和平常一样")
        static let travelling = LocalizedCopy(en: "Travelling today", zhHans: "今天在路上")
        static let old = LocalizedCopy(en: "Looking old today", zhHans: "今天有点显老")
        static let oldSlept = LocalizedCopy(en: "Slept less, so old today", zhHans: "昨晚睡得少，今天显老")
        static let oldNight = LocalizedCopy(en: "Poor rest, so old today", zhHans: "昨晚没歇好，今天显老")
        static let oldLate = LocalizedCopy(en: "Late to bed, so old today", zhHans: "昨晚睡得晚，今天显老")
        static let oldMoved = LocalizedCopy(en: "Moved less, so old today", zhHans: "昨天动得少，今天显老")
        static let oldStrain = LocalizedCopy(en: "Hard nights, so old today", zhHans: "这几晚没歇好，今天显老")
        static let unwell = LocalizedCopy(en: "Unwell: rest today", zhHans: "身体不适，多休息")
        static let noRecovery = LocalizedCopy(en: "Dashed road: no reading", zhHans: "虚线：今天没有读数")

        static func recovery(_ recovery: Recovery) -> LocalizedCopy {
            switch recovery {
            case .good: LocalizedCopy(en: "Downhill: good recovery", zhHans: "下坡：恢复很好")
            case .normal: LocalizedCopy(en: "Flat: normal recovery", zhHans: "平路：恢复正常")
            case .low: LocalizedCopy(en: "Uphill: low recovery", zhHans: "上坡：恢复偏低")
            case .veryLow: LocalizedCopy(en: "Steep: very low recovery", zhHans: "陡坡：恢复很低")
            }
        }

        static func energy(_ energy: Energy) -> LocalizedCopy {
            switch energy {
            case .high: LocalizedCopy(en: "Clear sky: high energy", zhHans: "天晴：精力充足")
            case .medium: LocalizedCopy(en: "Clouds: medium energy", zhHans: "多云：精力一般")
            case .low: LocalizedCopy(en: "Rain: low energy", zhHans: "下雨：精力偏低")
            }
        }
    }

    /// Every answer, for the catalogue tests: both languages, no forbidden word, and the room on the line.
    static let answerCatalog: [CopyEntry] = [
        CopyEntry("widget.answer.child", Reason.child),
        CopyEntry("widget.answer.child.slept", Reason.childSlept),
        CopyEntry("widget.answer.child.night", Reason.childNight),
        CopyEntry("widget.answer.child.moved", Reason.childMoved),
        CopyEntry("widget.answer.usual", Reason.usualSelf),
        CopyEntry("widget.answer.travelling", Reason.travelling),
        CopyEntry("widget.answer.old", Reason.old),
        CopyEntry("widget.answer.old.slept", Reason.oldSlept),
        CopyEntry("widget.answer.old.night", Reason.oldNight),
        CopyEntry("widget.answer.old.late", Reason.oldLate),
        CopyEntry("widget.answer.old.moved", Reason.oldMoved),
        CopyEntry("widget.answer.old.strain", Reason.oldStrain),
        CopyEntry("widget.answer.unwell", Reason.unwell),
        CopyEntry("widget.answer.recovery.good", Reason.recovery(.good)),
        CopyEntry("widget.answer.recovery.normal", Reason.recovery(.normal)),
        CopyEntry("widget.answer.recovery.low", Reason.recovery(.low)),
        CopyEntry("widget.answer.recovery.veryLow", Reason.recovery(.veryLow)),
        CopyEntry("widget.answer.recovery.none", Reason.noRecovery),
        CopyEntry("widget.answer.energy.high", Reason.energy(.high)),
        CopyEntry("widget.answer.energy.medium", Reason.energy(.medium)),
        CopyEntry("widget.answer.energy.low", Reason.energy(.low)),
    ]

    /// Every line at rest and the control's words, for the same tests.
    static let restCatalog: [CopyEntry] = [
        CopyEntry("widget.rest.easyDay", Rest.easyDay),
        CopyEntry("widget.rest.easyDay.lowRecovery", Rest.easyDayLowRecovery),
        CopyEntry("widget.rest.easyDay.veryLowRecovery", Rest.easyDayVeryLowRecovery),
        CopyEntry("widget.rest.high.walk", Rest.highWalk),
        CopyEntry("widget.rest.medium.walk", Rest.mediumWalk),
        CopyEntry("widget.rest.high.carryOn", Rest.highCarryOn),
        CopyEntry("widget.rest.medium.carryOn", Rest.mediumCarryOn),
        CopyEntry("widget.rest.high.outdoors", Rest.highOutdoors),
        CopyEntry("widget.rest.medium.outdoors", Rest.mediumOutdoors),
        CopyEntry("widget.rest.low.bedtime", Rest.lowBedtime),
        CopyEntry("widget.rest.low.thisEvening", Rest.lowThisEvening),
        CopyEntry("widget.rest.high.until", Rest.until(.high)),
        CopyEntry("widget.rest.medium.until", Rest.until(.medium)),
        CopyEntry("widget.rest.low.until", Rest.until(.low)),
        CopyEntry("widget.rest.high.today", Rest.today(.high)),
        CopyEntry("widget.rest.medium.today", Rest.today(.medium)),
        CopyEntry("widget.rest.low.today", Rest.today(.low)),
        CopyEntry("widget.why", why),
        CopyEntry("widget.tapHint", tapHint),
    ]

    /// The gallery's sentences, for the same tests but the room on the line.
    static let galleryCatalog: [CopyEntry] = [
        CopyEntry("widget.gallery", galleryDescription),
        CopyEntry("widget.gallery.still", stillGalleryDescription),
    ]
}
