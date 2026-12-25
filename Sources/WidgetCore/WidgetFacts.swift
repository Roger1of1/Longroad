import Foundation
import SceneEngine
import VitalsCore

/// The words over the Home Screen widget's picture (25 December 2026, D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, section
/// 3.13, and 3.10 (h) for the lines Home has no sentence for). Pure: what the widget says is read from one entry of its timeline and
/// nothing else.
///
/// - **At rest** there is one line. In the morning it is last night, with the hours where they are known: "Slept 5 h 50, so you look
///   old", "Slept 7 h 30, as usual". After that it is the day's sentence, in Home's own words.
/// - **One touch answers it** and names the whole picture: the line turns into the person's number beside their usual, for what the
///   line was about, and a word stands by the sky's piece and one in the hill. `WidgetTap` knows for how long, `WidgetLine` puts both
///   together for the view.
/// - **While a focus session runs** the line is the session's, at any hour: nobody who sits and reads is told to walk. A touch leaves it
///   and names the sky and the hill.
///
/// One reading has one name and one set of states everywhere: energy is high, medium or low, recovery good, normal, low or very low,
/// as on Home and in Details. A number is said only where it agrees with the line it answers: two readings of one night never
/// contradict each other.
public enum WidgetFacts {

    /// What a line is about, by the part of Home's picture that says more about it. The raw values are the names the link into the app
    /// carries (`WidgetCoreConstants.sceneURL(answering:)`, `AppLink` in the app).
    public enum Part: String, Sendable, CaseIterable {
        case person, recovery, energy
    }

    /// What a running focus session has the person do (`SceneWidgetEntry.session`).
    public enum Session: Sendable, Equatable {
        /// To focus until the walk; nil: until when is not known here.
        case focusing(until: Date?)
        case walking(until: Date)
        /// A workout, which ends when the person does.
        case exercising
    }

    /// The words over the picture at one moment.
    public struct Words: Sendable, Equatable {
        /// The line along the picture's top.
        public let line: String
        /// By the sky's piece: what the sky says. nil at rest, and on a sky without a reading.
        public let energy: String?
        /// In the hill: what its slope says, or its dashed road. nil at rest, and where the line says why the road is dashed.
        public let recovery: String?

        public init(line: String, energy: String? = nil, recovery: String? = nil) {
            self.line = line
            self.energy = energy
            self.recovery = recovery
        }

        /// All of them as one text, for VoiceOver.
        public func spoken(_ language: CopyLanguage) -> String {
            [line, energy, recovery].compactMap { $0 }.joined(separator: WidgetFacts.stop.text(language))
        }
    }

    /// What one entry says.
    public struct Saying: Sendable, Equatable {
        /// The line while nobody has touched it.
        public let rest: Words
        /// What that line is about; nil: the day, which Home says in its headline.
        public let about: Part?
        /// The words after a touch; nil where they would say nothing the picture does not say already.
        public let answer: Words?
    }

    /// The words of `parameters`' picture at `now`, the date of its entry.
    ///
    /// - `session`: what a running focus session has the person do; nil: none runs.
    /// - `isMorning`: the hours in which the line is last night (`morningEnds(setAt:calendar:)`).
    /// - `energyUntil`: when the energy drawn now ends today; nil: not before the day does.
    public static func saying(
        _ parameters: SceneParameters, session: Session? = nil, isMorning: Bool, energyUntil: Date?, at now: Date, calendar: Calendar,
        language: CopyLanguage
    ) -> Saying {
        let focus: Line? = session.map { Line(Self.line($0, calendar: calendar, language: language), about: nil, number: nil) }
        let night: Line? = isMorning && !isAboutTheSystem(parameters) ? lastNight(parameters, language: language) : nil
        let resting: Line = focus ?? night ?? day(
            parameters, isMorning: isMorning, energyUntil: energyUntil, at: now, calendar: calendar, language: language
        )
        let line: String = resting.number ?? resting.text
        let energy: String? = Energy(parameters).map { Picture.energy($0).text(language) }
        let hill: String? = hillWord(parameters, language: language)
        // Once: not under a line that is the hill's own word, or that says which night it waits for. A session's line over a picture
        // without a reading has nothing to add: a touch opens the app there, as it does before the session and after it.
        let isSaid: Bool = line == hill || line == Rest.nightAwaited.text(language)
        let isBlank: Bool = session != nil && energy == nil && Recovery(parameters) == nil
        let recovery: String? = isSaid || isBlank ? nil : hill
        let saysMore: Bool = resting.number != nil || energy != nil || recovery != nil
        return Saying(
            rest: Words(line: resting.text), about: resting.about,
            answer: saysMore ? Words(line: line, energy: energy, recovery: recovery) : nil
        )
    }

    /// When the morning ends whose day the settlement at `setAt` began: 11:00, or two hours after a settlement later than 9:00.
    public static func morningEnds(setAt: Date, calendar: Calendar) -> Date {
        let twoHours: Date = setAt.addingTimeInterval(2 * 3_600)
        guard let eleven = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: setAt) else { return twoHours }
        return max(eleven, twoHours)
    }

    /// The line while a focus session runs, in Home's words. A stretch's end is planned, no estimate, so it is said to the minute; Home,
    /// whose words follow the clock, says "about" and five minutes.
    static func line(_ session: Session, calendar: Calendar, language: CopyLanguage) -> String {
        switch session {
        case .focusing(let end?): Focus.until.text(language, [Name.clock: clock(end, calendar: calendar, language: language)])
        case .focusing(nil): WidgetCopy.focusing.text(language)
        case .walking(let end): Focus.walkUntil.text(language, [Name.clock: clock(end, calendar: calendar, language: language)])
        case .exercising: WidgetCopy.exercising.text(language)
        }
    }

    /// The gallery's line: an ordinary good day's, over the sample's picture; no one's data.
    public static func sample(_ language: CopyLanguage) -> String {
        Rest.sampleWalk.text(language, [Name.minutes: "25"])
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

    /// The nights the hill is read over, in words; the same number as Home's key row (`InsightsConstants.Series.rolling7Days`).
    static let hillNights = 7

    /// What the hill says, or its dashed road, in the words of Home's cell: waiting while last night is on its way, which the picture shows
    /// by its empty sky too; else no reading. nil under a word about the system ("Waiting on sleep data"): it says why already. The picture
    /// does not carry whether the person's usual is still being learned; Home's cell says "Learning" then, and this "No recovery reading".
    private static func hillWord(_ parameters: SceneParameters, language: CopyLanguage) -> String? {
        let nights: [String: String] = [Name.nights: String(hillNights)]
        if let recovery = Recovery(parameters) { return Picture.recovery(recovery).text(language, nights) }
        if isAboutTheSystem(parameters) { return nil }
        return Energy(parameters) == nil ? Picture.recoveryWaiting.text(language, nights) : Picture.noRecovery.text(language)
    }

    /// The day's sentence is no advice: a word about the connection, a night still awaited, an older day's words. It is said as it is,
    /// at any hour.
    private static func isAboutTheSystem(_ parameters: SceneParameters) -> Bool {
        parameters.advice == nil && !parameters.subtitle.isEmpty
    }

    // MARK: - The line at rest

    /// A line at rest, and what a touch makes of it.
    private struct Line {
        let text: String
        let about: Part?
        /// The person's number beside their usual for what the line is about; nil: the line stays.
        let number: String?

        init(_ text: String, about: Part?, number: String?) {
            self.text = text
            self.about = about
            self.number = number
        }
    }

    /// The morning's line, last night (section 3.13 (a)'s table); nil where the day's line has the morning too: nothing known about
    /// the night, an unwell or a travelling day, an easy day that the hill asks for.
    ///
    /// Why he looks so is said with the hours where they are the reason, and once: on the second morning of the same age for the same
    /// hours the plain pair stands instead ("funny once").
    private static func lastNight(_ parameters: SceneParameters, language: CopyLanguage) -> Line? {
        let pair: String? = nightPair(parameters, language: language)
        if let level = parameters.figureAge, let reason = Why.reason(level, parameters.figureAgeCause) {
            guard parameters.figureAgeCause == .sleepLength, let pair, let night = parameters.readout?.night else {
                return Line(reason.text(language), about: .person, number: nil)
            }
            if parameters.readout?.isAgeRepeated == true { return Line(pair, about: .person, number: nil) }
            let joke: LocalizedCopy = level == .child ? Why.childSleptHours : Why.oldSleptHours
            return Line(joke.text(language, [Name.asleep: hours(night.asleepMinutes, language)]), about: .person, number: pair)
        }
        guard isUsualSelf(parameters), !isEasyDayOfTheHill(parameters), let pair, let night = parameters.readout?.night else { return nil }
        guard abs(night.asleepMinutes - night.usualMinutes) <= NightHours.mostMinutesAsUsual else {
            return Line(pair, about: .person, number: nil)
        }
        return Line(Rest.asUsual.text(language, [Name.asleep: hours(night.asleepMinutes, language)]), about: .person, number: pair)
    }

    /// The day's line: Home's sentence. Two of its own: an easy day says that the hill asks for it. Without a sentence, how much energy
    /// there is and until when, or in the morning who he is today; a picture with no reading at all says that it waits for last night,
    /// and the line is never empty.
    private static func day(
        _ parameters: SceneParameters, isMorning: Bool, energyUntil: Date?, at now: Date, calendar: Calendar, language: CopyLanguage
    ) -> Line {
        let pair: String? = nightPair(parameters, language: language)
        if !parameters.subtitle.isEmpty {
            if isEasyDayOfTheHill(parameters) {
                let copy: LocalizedCopy = Recovery(parameters) == .low ? Rest.easyDayLowRecovery : Rest.easyDayVeryLowRecovery
                return Line(copy.text(language), about: .recovery, number: belowUsual(parameters, language: language))
            }
            // The app opens on its headline, which is this sentence with the steps behind it.
            return Line(parameters.subtitle, about: nil, number: walkSteps(parameters, language: language) ?? pair)
        }
        let person: LocalizedCopy? = Why.plain(parameters.figureAge, parameters.figureAgeCause)
        if let person, isMorning || Energy(parameters) == nil {
            return Line(person.text(language), about: .person, number: pair)
        }
        guard let energy = Energy(parameters) else {
            let hill: String? = Recovery(parameters) == nil ? nil : hillWord(parameters, language: language)
            return Line(hill ?? Rest.nightAwaited.text(language), about: .recovery, number: pair)
        }
        let text: String
        if let energyUntil {
            // The quarter hour Home names in the last moment before the change, never an earlier one: this line stands until then, and a
            // time rounded down would stand there after it had passed.
            let last: Date = energyUntil.addingTimeInterval(-1)
            let end: Date = ApproximateClock.quarterHour(energyUntil, after: last, calendar: calendar)
            text = Rest.until(energy).text(language, [Name.clock: clock(end, calendar: calendar, language: language)])
        } else if energy == .low, isEvening(now, calendar: calendar) {
            text = Rest.lowThisEvening.text(language)
        } else {
            text = Rest.today(energy).text(language)
        }
        return Line(text, about: .energy, number: pair)
    }

    /// An easy day under a low or a very low hill: the line says so, because the hill is why.
    private static func isEasyDayOfTheHill(_ parameters: SceneParameters) -> Bool {
        guard parameters.advice == .easyDay else { return false }
        let recovery: Recovery? = Recovery(parameters)
        return recovery == .low || recovery == .veryLow
    }

    /// A grown-up on an ordinary day, or with body age turned off: nothing about today's age to say in the hours' place.
    private static func isUsualSelf(_ parameters: SceneParameters) -> Bool {
        switch parameters.figureAge {
        case .child, .old: false
        case .middle, nil: parameters.figureAgeCause == .usual || parameters.figureAgeCause == nil
        }
    }

    /// From five in the afternoon to the end of the day, which is 04:00 (`WidgetCoreConstants.horizonHour`).
    static func isEvening(_ date: Date, calendar: Calendar) -> Bool {
        let hour: Int = calendar.component(.hour, from: date)
        return hour >= eveningHour || hour < WidgetCoreConstants.horizonHour
    }

    private static let eveningHour = 17

    // MARK: - The numbers

    /// "Slept 5 h 50, usually 7 h 36". nil without the two numbers, and where they would not bear out the reason of today's age: a child
    /// for a longer night, or an old man for a shorter one, that is within half an hour of the usual. On any other morning the widget
    /// calls such a night "as usual".
    private static func nightPair(_ parameters: SceneParameters, language: CopyLanguage) -> String? {
        guard let night = parameters.readout?.night else { return nil }
        if parameters.figureAgeCause == .sleepLength {
            let more: Int = night.asleepMinutes - night.usualMinutes
            switch parameters.figureAge {
            case .child: guard more > NightHours.mostMinutesAsUsual else { return nil }
            case .old: guard more < -NightHours.mostMinutesAsUsual else { return nil }
            case .middle, nil: break
            }
        }
        return Number.night.text(
            language, [Name.asleep: hours(night.asleepMinutes, language), Name.usual: hours(night.usualMinutes, language)]
        )
    }

    /// "Recovery 12% below usual". nil where the week is not below the usual (`DayReadout.recoveryPercent` is nil near it): the hill is
    /// steep for another reason then.
    private static func belowUsual(_ parameters: SceneParameters, language: CopyLanguage) -> String? {
        guard let percent = parameters.readout?.recoveryPercent, percent < 0 else { return nil }
        return Number.recovery.text(language, [Name.percent: String(-percent)])
    }

    /// "5,800 steps a day, goal 8,000", where a walk is advised and these steps gave it its length.
    private static func walkSteps(_ parameters: SceneParameters, language: CopyLanguage) -> String? {
        guard case .walk? = parameters.advice, let steps = parameters.readout?.walkSteps else { return nil }
        return Number.steps.text(language, [Name.typical: grouped(steps.typical), Name.goal: grouped(steps.goal)])
    }

    /// Hours and minutes without the last unit, as said aloud: "5 h 50", "7 h 05", "8 h"; under an hour "45 min".
    static func hours(_ minutes: Int, _ language: CopyLanguage) -> String {
        let total: Int = max(minutes, 0)
        let whole = String(total / 60)
        let rest: Int = total % 60
        if total < 60 { return Hours.underAnHour.text(language, [Name.minutes: String(rest)]) }
        if rest == 0 { return Hours.whole.text(language, [Name.hours: whole]) }
        return Hours.both.text(language, [Name.hours: whole, Name.minutes: (rest < 10 ? "0" : "") + String(rest)])
    }

    /// Steps with a comma at the thousands, in both languages.
    static func grouped(_ number: Int) -> String {
        let digits: [Character] = Array(String(max(number, 0)))
        var text = ""
        for (index, digit) in digits.enumerated() {
            if index > 0, (digits.count - index) % 3 == 0 { text.append(",") }
            text.append(digit)
        }
        return text
    }

    /// `date` on the clock, written as the day's sentence writes its own ("In bed by 11 PM"), so one line never mixes two styles.
    private static func clock(_ date: Date, calendar: Calendar, language: CopyLanguage) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return ClockText.text(minuteOfDay: (parts.hour ?? 0) * 60 + (parts.minute ?? 0), language: language)
    }
}
