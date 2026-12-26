import Foundation

/// What the scene Home's sample day shows in each of its places and modes (D-UI-25, 25 December 2026;
/// `docs/plans/2026-12-24-clear-first-minute.md`, 3.1, 3.2 and 3.9; since D-UI-29, later that day, one day without choices on the first screen
/// and on Home, `docs/plans/2026-12-25-coast-and-pages.md`, 8.2). Pure; tested on Linux too. The words are the view's
/// (`SampleHomeScreen`), by the keys here.
///
/// | Mode | When | Headline | Buttons | Header | A touch on the picture |
/// |---|---|---|---|---|---|
/// | opening | the first launch | what the app is | "Use my data", "Look around first" | nothing | opens the part's page |
/// | looking | Home, Health not asked for | the day's own sentence | "Use my data" | Details, Settings | opens the part's page |
/// | waiting | Home, Health asked for | where their own day is | Home's own two | Details, Settings | opens the part's page |
/// | trying | "How it works", from Settings | what the app is, then what the taken day means | the three days, "Close" | nothing | on the person: the next day |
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

    public enum Buttons: Sendable, Equatable {
        /// "Use my data" and "Look around first".
        case start
        /// "Use my data" alone.
        case useMyData
        /// Home's own: "Focus 40 min" and "How do you feel?".
        case home
        /// "Close" alone.
        case close
    }

    /// The day that is drawn until another is taken; on the first screen and on Home the only one.
    public static let firstDay: SampleDay = .rested

    public let headline: Headline
    /// Which of the three days to try is marked, where they stand in the foot card; nil: none are offered, and the picture's parts open
    /// their pages.
    public let marked: SampleDay?
    public let buttons: Buttons
    /// The header's Details button, with the grabber and the pull that opens it, and its Settings button.
    public let showsDetails: Bool
    public let showsSettings: Bool

    /// The three days to try stand in the foot card.
    public var offersDays: Bool {
        marked != nil
    }

    /// `taken`: the day taken in "How it works", which alone offers them; nil before the first. `status`: the person's own day
    /// (`SampleStatus.make`), nil until Health is asked for; only Home reads it.
    public static func make(place: Place, taken: SampleDay? = nil, status: SampleStatus? = nil) -> SampleHomePlan {
        switch place {
        case .firstLaunch:
            return SampleHomePlan(headline: .opening, marked: nil, buttons: .start, showsDetails: false, showsSettings: false)
        case .home:
            guard let status else {
                return SampleHomePlan(headline: .sentence, marked: nil, buttons: .useMyData, showsDetails: true, showsSettings: true)
            }
            return SampleHomePlan(headline: .status(status), marked: nil, buttons: .home, showsDetails: true, showsSettings: true)
        case .settings:
            let headline: Headline = taken.map(Headline.meaning) ?? .opening
            return SampleHomePlan(headline: headline, marked: taken ?? firstDay, buttons: .close, showsDetails: false, showsSettings: false)
        }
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
