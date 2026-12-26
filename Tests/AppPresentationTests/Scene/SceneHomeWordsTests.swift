import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing

/// Which states still speak on the scene Home, and what Details says first (`SceneHomeWords`, `DayLine`; D-UI-30, 26 December 2026,
/// `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, 2.2). Until that day every day had its sentence over the picture. Runs on
/// Linux too.
@Suite("What Home still says, and what Details says first")
struct SceneHomeWordsTests {

    /// Every state of the chrome, and what Home says in it without a session.
    static let states: [(chrome: SceneChromeState, words: SceneHomeWords?)] = [
        (.pendingEntitlement(drawsLastScene: true), nil),
        (.pendingEntitlement(drawsLastScene: false), nil),
        (.locked(.trialEnded), nil),
        (.notice(.startFailed), .notice(.startFailed)),
        (.setup(.completeProfileInHealth), .setup(.completeProfileInHealth)),
        (.setup(.connectWhoop), .setup(.connectWhoop)),
        (.trialEndingSoon, .trialEnding),
        (.firstRun(.fetchingHistory), nil),
        (.firstRun(.waitingForFirstScore), nil),
        (.subtitle("Walk 25 min today"), nil),
        (.subtitle("Waiting on sleep data"), nil),
        (.empty, nil),
    ]

    @Test("On an ordinary day the picture stands alone: a sentence on the day, a wait and an empty line say nothing on Home; what only the person can do is asked, and the trial's end")
    func ordinary() {
        for (chrome, words) in Self.states {
            #expect(SceneHomeWords.resolve(chrome: chrome, isInSession: false) == words, "\(chrome)")
        }
    }

    @Test("A running session speaks in the place of all of them but a notice, which is the answer to what was just done")
    func session() {
        for (chrome, words) in Self.states {
            let expected: SceneHomeWords = if case .notice? = words { .notice(.startFailed) } else { .session }
            #expect(SceneHomeWords.resolve(chrome: chrome, isInSession: true) == expected, "\(chrome)")
        }
    }

    // MARK: - The day in one sentence

    private static let person = FigureAgeReadout.State.reading(FigureAgeReadout(level: .old, reason: .sleepLength))

    @Test("Details begins with the day's own sentence")
    func ownSentence() {
        let line = DayLine.make(sentence: "Walk 25 min today", parts: ScenePart.allCases, person: Self.person, sky: .waiting)
        #expect(line == .sentence("Walk 25 min today"))
        // Also before the readings are in.
        #expect(DayLine.make(sentence: "Waiting on sleep data", parts: [], person: .waiting, sky: .waiting) == .sentence("Waiting on sleep data"))
    }

    @Test("A day without one is told by the person, else by the sky, else by the road; and nothing is said while nothing is known")
    func toldByAPart() {
        for none in [nil, ""] as [String?] {
            #expect(DayLine.make(sentence: none, parts: ScenePart.allCases, person: Self.person, sky: .waiting) == .part(.you))
            #expect(DayLine.make(sentence: none, parts: ScenePart.allCases, person: .waiting, sky: .waiting) == .part(.hill))
            #expect(DayLine.make(sentence: none, parts: [.sky, .hill], person: Self.person, sky: .waiting) == .part(.hill), "body age is off")
            #expect(DayLine.make(sentence: none, parts: [], person: Self.person, sky: .waiting) == nil)
        }
    }
}
