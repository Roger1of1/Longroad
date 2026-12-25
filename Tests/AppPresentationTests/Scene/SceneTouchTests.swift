import Foundation
import Insights
import SceneEngine
import Testing
@testable import AppPresentation

/// What a touch on the scene Home does, and how long its answer stands (D-UI-25; the plan's 3.4 and 3.10 b).
@Suite("Scene Home: a touch answers, the second one opens the page")
struct SceneTouchTests {

    private static let walk = SceneDayAdvice(fact: CatalogLine("scene.answer.fact.steps \(CatalogLine.text)", .count(8100)), page: .road)

    @Test("Every part answers at the first touch and opens its own page at the second, and the answer is still there under it")
    func firstAnswersSecondOpens() {
        let pages: [ScenePart: HomeLayout.Entry] = [.sky: .weather, .hill: .slope, .you: .figureAge]
        #expect(Set(pages.keys) == Set(ScenePart.allCases))
        for (part, page) in pages {
            var touch = SceneTouch()
            #expect(touch.touch(.part(part), day: Self.walk) == nil && touch.asked == .part(part) && touch.part == part, "\(part)")
            #expect(touch.touch(.part(part), day: Self.walk) == .page(page) && touch.asked == .part(part), "\(part)")
        }
    }

    @Test("Another part answers in its turn; the words over an answer are its second touch; an empty place puts it away")
    func otherParts() {
        var touch = SceneTouch()
        for part in ScenePart.allCases {
            #expect(touch.touch(.part(part), day: nil) == nil && touch.part == part, "\(part)")
        }
        #expect(touch.touch(.words, day: Self.walk) == .page(.figureAge) && touch.part == .you)
        #expect(touch.touch(.nothing, day: Self.walk) == nil && touch.asked == nil)
        #expect(touch.touch(.nothing, day: Self.walk) == nil && touch.asked == nil, "nothing to put away")
    }

    @Test("The day's sentence: first the fact, then its page; without a fact the page at once; advice without a page opens Details")
    func theDaysSentence() {
        var touch = SceneTouch()
        #expect(touch.touch(.words, day: Self.walk) == nil && touch.asked == .day && touch.part == nil)
        #expect(touch.touch(.words, day: Self.walk) == .page(.road) && touch.asked == .day)
        #expect(touch.touch(.part(.hill), day: Self.walk) == nil && touch.part == .hill, "a part answers over it")

        for (day, opens) in [
            (SceneDayAdvice(fact: nil, page: .slope), SceneTouch.Opening.page(.slope)), (SceneDayAdvice.none, .details),
        ] {
            var plain = SceneTouch()
            #expect(plain.touch(.words, day: day) == opens && plain.asked == nil, "\(day)")
        }
    }

    @Test("Words that are no advice (a state of the system, the first run) take no touch")
    func systemWords() {
        var touch = SceneTouch()
        #expect(touch.touch(.words, day: nil) == nil && touch.asked == nil)
        // The evening took the sentence away while its fact stood: the next touch opens nothing.
        touch = SceneTouch(asked: .day)
        #expect(touch.touch(.words, day: nil) == nil)
        touch.putAway()
        #expect(touch.asked == nil)
    }

    @Test("A finger that has gone where the Notebook's pull begins is no touch any more, wherever it lifts")
    func stayed() {
        #expect(SceneTouch.stayed(farthest: 0) && SceneTouch.stayed(farthest: NotebookMotion.Pull.startDistance - 0.01))
        #expect(!SceneTouch.stayed(farthest: NotebookMotion.Pull.startDistance) && !SceneTouch.stayed(farthest: 200))
    }

    @Test("An answer stands for eight seconds, and for as long as it is wanted under VoiceOver, Switch Control and accessibility text sizes")
    func hold() {
        #expect(SceneTouch.hold(voiceOver: false, switchControl: false, accessibilitySize: false) == 8)
        for assisted in [(true, false, false), (false, true, false), (false, false, true), (true, true, true)] {
            #expect(SceneTouch.hold(voiceOver: assisted.0, switchControl: assisted.1, accessibilitySize: assisted.2) == nil, "\(assisted)")
        }
    }
}

/// The line that says the picture can be touched (the plan's 3.10 d and 3.12 d).
@Suite("Scene Home: the hint stands until the first touch, at most for a day")
struct SceneTouchHintTests {

    private static let first = LocalDay(year: 2027, month: 1, day: 3)

    @Test("On the person's own Home it stands on the first day it showed, and on no later one")
    func ownHome() {
        #expect(SceneTouchHint.new.stands(on: Self.first, isSample: false))
        let shown: SceneTouchHint = SceneTouchHint.new.shown(on: Self.first)
        #expect(shown.stands(on: Self.first, isSample: false), "later the same day")
        #expect(!shown.stands(on: Self.first.adding(days: 1), isSample: false))
        #expect(shown.shown(on: Self.first.adding(days: 1)) == shown, "the first day stays the first")
        #expect(SceneTouchHint(rawValue: shown.rawValue) == shown, "what the app stores says the same")
    }

    @Test("On the sample day it stands until something has been touched, however long that takes")
    func sample() {
        let shown: SceneTouchHint = SceneTouchHint.new.shown(on: Self.first)
        for hint in [SceneTouchHint.new, shown] {
            #expect(hint.stands(on: Self.first.adding(days: 30), isSample: true))
        }
    }

    @Test("Touched once, on either: never again, on either")
    func learned() {
        for isSample in [false, true] {
            #expect(!SceneTouchHint.learned.stands(on: Self.first, isSample: isSample))
        }
        #expect(SceneTouchHint.learned.shown(on: Self.first) == .learned)
    }

    @Test("The line names what can be touched: the road, never the hill (a flat day has none), and the person only where the person answers", arguments: CatalogText.Language.allCases)
    func line(language: CatalogText.Language) {
        let all: String = CatalogText.shared.words(SceneTouchHint.line(personAnswers: true), language)
        let two: String = CatalogText.shared.words(SceneTouchHint.line(personAnswers: false), language)
        let (road, sky, person) = language == .english ? ("road", "sky", "person") : ("路", "天空", "小人")
        #expect(all.contains(road) && all.contains(sky) && all.contains(person), "\(all)")
        #expect(two.contains(road) && two.contains(sky) && !two.contains(person), "\(two)")
    }
}
