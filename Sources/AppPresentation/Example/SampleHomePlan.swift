import Foundation

/// Which sample day is drawn, and what the person has done with the choices (D-UI-25, 25 December 2026). One value for the first
/// screen and for Home after it, so that the picture they last looked at is the one that stays.
public struct SampleChoice: Sendable, Equatable {
    /// The day drawn.
    public private(set) var day: SampleDay
    /// They have taken a day: its words stand over the picture in place of the opening ones.
    public private(set) var hasTaken = false
    /// They have taken one while their own day is on its way. Until then no choice is marked there: a marked one reads as the app's
    /// word about them (a test with three first-time users, the plan's 3.12 c).
    public private(set) var hasTakenWhileWaiting = false
    /// On Home, before Health is asked for: the choices stand in the card again ("Try another day"), not the day's readings.
    public private(set) var triesAnotherDay = false

    /// The first of the days, untouched.
    public init(day: SampleDay = .rested) {
        self.day = day
    }

    /// A choice was touched, or the person in the picture, which takes the next.
    public mutating func take(_ day: SampleDay, whileWaiting: Bool = false) {
        self.day = day
        if whileWaiting {
            hasTakenWhileWaiting = true
        } else {
            hasTaken = true
        }
    }

    /// "Try another day": the choices come back, with the words of the day drawn.
    public mutating func tryAnotherDay() {
        triesAnotherDay = true
    }

    /// "Look around first": the day drawn stands as an ordinary day does, with its sentence and its readings.
    public mutating func lookAround() {
        triesAnotherDay = false
    }
}

/// What the scene Home's sample day shows in each of its places and modes (D-UI-25, 25 December 2026;
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.1, 3.2, 3.9 and, where they differ, 3.10 f and 3.12 b to e). Pure;
/// tested on Linux too. The words are the view's (`SampleHomeScreen`), by the keys here.
///
/// | Mode | When | Headline | Card | Buttons | Header |
/// |---|---|---|---|---|---|
/// | choosing | the first launch; "How it works"; "Try another day" | the opening words, then the day's | the three days, the drawn one marked | "Use my data", "Look around first"; from Settings "Close" | nothing; on Home Settings |
/// | looking | Home, Health not asked for | the day's own sentence | its three readings | "Use my data", "Try another day" | Details, Settings |
/// | waiting | Home, Health asked for | where their own day is | the three days, none marked until one is taken | Home's own two | Details, Settings |
///
/// While waiting no reading of the sample is shown: under "Drawing your own day now" it was read as one's own.
public struct SampleHomePlan: Sendable, Equatable {

    /// Where the page stands.
    public enum Place: Sendable, Equatable, CaseIterable {
        /// The first screen of a fresh install.
        case firstLaunch
        /// Home, until the person's own first picture.
        case home
        /// "How it works", from Settings.
        case settings
    }

    public enum Headline: Sendable, Equatable {
        /// What the app is, with its quieter line.
        case opening
        /// What the taken day's hill, sky and person mean, with its quieter line.
        case meaning(SampleDay)
        /// The day's own sentence.
        case sentence
        case status(SampleStatus)
    }

    public enum Row: Sendable, Equatable {
        /// The three days to try, one of them marked, or none.
        case choices(marked: SampleDay?, prompt: Prompt)
        /// The day's three readings.
        case readings
    }

    /// The line over the choices.
    public enum Prompt: Sendable, Equatable, CaseIterable {
        case tapOne
        case whileYouWait

        public var key: String {
            switch self {
            case .tapOne: "scene.sample.prompt"
            case .whileYouWait: "scene.sample.prompt.waiting"
            }
        }
    }

    public enum Buttons: Sendable, Equatable {
        /// "Use my data" and a quiet one.
        case start(quiet: Quiet)
        /// Home's own: "Start focus" and "How do you feel?".
        case home
        /// "Close" alone.
        case close
    }

    public enum Quiet: Sendable, Equatable {
        case lookAround
        case tryAnotherDay
    }

    public let headline: Headline
    public let row: Row
    public let buttons: Buttons
    /// The header's Details button, with the pull that opens it, and its Settings button.
    public let showsDetails: Bool
    public let showsSettings: Bool

    /// `status`: the person's own day (`SampleStatus.make`); nil until Health is asked for. Only Home reads it.
    public static func make(place: Place, choice: SampleChoice, status: SampleStatus?) -> SampleHomePlan {
        if place == .home {
            if let status {
                let marked: SampleDay? = choice.hasTakenWhileWaiting ? choice.day : nil
                return SampleHomePlan(
                    headline: .status(status), row: .choices(marked: marked, prompt: .whileYouWait), buttons: .home, showsDetails: true,
                    showsSettings: true
                )
            }
            if !choice.triesAnotherDay {
                return SampleHomePlan(
                    headline: .sentence, row: .readings, buttons: .start(quiet: .tryAnotherDay), showsDetails: true, showsSettings: true
                )
            }
        }
        // On Home the day drawn has been looked at already: its words stand there at once.
        let saysMeaning: Bool = choice.hasTaken || place == .home
        return SampleHomePlan(
            headline: saysMeaning ? .meaning(choice.day) : .opening, row: .choices(marked: choice.day, prompt: .tapOne),
            buttons: place == .settings ? .close : .start(quiet: .lookAround), showsDetails: false, showsSettings: place == .home
        )
    }

    /// The person's own day is on its way: a day taken now is one to pass the time with (`SampleChoice.hasTakenWhileWaiting`).
    public var isWaiting: Bool {
        if case .status = headline { return true }
        return false
    }
}

// MARK: - The days' words

extension SampleDay {
    /// The choice's word.
    public var titleKey: String {
        switch self {
        case .rested: "scene.sample.day.rested"
        case .usual: "scene.sample.day.usual"
        case .wornOut: "scene.sample.day.wornOut"
        }
    }

    /// What the day's hill and sky mean.
    public var meaningKey: String {
        switch self {
        case .rested: "scene.sample.meaning.rested"
        case .usual: "scene.sample.meaning.usual"
        case .wornOut: "scene.sample.meaning.wornOut"
        }
    }

    /// Who the person in the picture is, and why they look so.
    public var personKey: String {
        switch self {
        case .rested: "scene.sample.person.rested"
        case .usual: "scene.sample.person.usual"
        case .wornOut: "scene.sample.person.wornOut"
        }
    }
}
