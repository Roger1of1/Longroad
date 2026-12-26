import Foundation
import Insights
import SceneEngine
import Testing
import TestSupport
@testable import AppPresentation

/// What a touch on the scene Home's picture does (D-UI-29; `docs/plans/2026-12-25-coast-and-pages.md`, section 8). Until later on 25 December
/// 2026 the first touch was answered in the headline's place and the second opened the page (D-UI-25), and this suite pinned the two.
@Suite("Scene Home: one touch on the picture opens the page that explains it")
struct SceneTouchTests {

    @Test("Every part opens a page of its own, and VoiceOver's action carries the name of that page", arguments: [
        (ScenePart.sky, HomeLayout.Entry.weather, "Energy", "精力"), (.hill, .slope, "Recovery", "恢复"),
        (.you, .figureAge, "You today", "今天的你"),
    ])
    func pages(part: ScenePart, page: HomeLayout.Entry, english: String, chinese: String) {
        #expect(part.page == page)
        #expect(CatalogText.shared.words(part.pageName, .english) == english)
        #expect(CatalogText.shared.words(part.pageName, .chinese) == chinese)
        #expect(Set(ScenePart.allCases.map(\.page)).count == ScenePart.allCases.count)
    }

    @Test("A finger that has gone where the Notebook's pull begins is no touch any more, wherever it lifts")
    func stayed() {
        #expect(SceneTouch.stayed(farthest: 0) && SceneTouch.stayed(farthest: NotebookMotion.Pull.startDistance - 0.01))
        #expect(!SceneTouch.stayed(farthest: NotebookMotion.Pull.startDistance) && !SceneTouch.stayed(farthest: 200))
    }
}

/// The caption that says the picture can be touched (the plan's 8.1; its days are those of the plan of 24 December 2026, 3.10 d and 3.12 d).
@Suite("Scene Home: the caption stands until the first touch, at most for a day")
struct SceneTouchHintTests {

    private static let first = LocalDay(year: 2027, month: 1, day: 3)

    private static func caption(
        _ hint: SceneTouchHint, parts: [ScenePart] = ScenePart.allCases, on day: LocalDay = first, isSample: Bool = false, voiceOver: Bool = false
    ) -> CatalogLine? {
        hint.caption(parts: parts, on: day, isSample: isSample, voiceOver: voiceOver)
    }

    @Test("On the person's own Home it stands on the first day it showed, and on no later one")
    func ownHome() {
        #expect(SceneTouchHint.new.stands(on: Self.first, isSample: false))
        let shown: SceneTouchHint = SceneTouchHint.new.shown(on: Self.first)
        #expect(shown.stands(on: Self.first, isSample: false), "later the same day")
        #expect(!shown.stands(on: Self.first.adding(days: 1), isSample: false))
        #expect(shown.shown(on: Self.first.adding(days: 1)) == shown, "the first day stays the first")
        #expect(SceneTouchHint(rawValue: shown.rawValue) == shown, "what the app stores says the same")
        #expect(Self.caption(shown) != nil && Self.caption(shown, on: Self.first.adding(days: 1)) == nil)
    }

    @Test("On the sample day it stands until something has been touched, however long that takes")
    func sample() {
        let shown: SceneTouchHint = SceneTouchHint.new.shown(on: Self.first)
        for hint in [SceneTouchHint.new, shown] {
            let later: LocalDay = Self.first.adding(days: 30)
            #expect(hint.stands(on: later, isSample: true) && Self.caption(hint, on: later, isSample: true) != nil)
        }
    }

    @Test("Touched once, on either: never again, on either")
    func learned() {
        for isSample in [false, true] {
            #expect(!SceneTouchHint.learned.stands(on: Self.first, isSample: isSample))
            #expect(Self.caption(.learned, isSample: isSample) == nil)
        }
        #expect(SceneTouchHint.learned.shown(on: Self.first) == .learned)
    }

    @Test("Not where a touch opens nothing, and not with VoiceOver on, which has the picture's actions instead")
    func notWithoutATouch() {
        for isSample in [false, true] {
            #expect(Self.caption(.new, isSample: isSample) != nil)
            #expect(Self.caption(.new, parts: [], isSample: isSample) == nil)
            #expect(Self.caption(.new, isSample: isSample, voiceOver: true) == nil)
        }
    }

    @Test("It names what can be touched: the road, never the hill (a flat day has none), and the person only where he opens a page", arguments: [
        (CatalogText.Language.english, "Tap the road, the sky or the person", "Tap the road or the sky"),
        (.chinese, "点一点路、天空或小人", "点一点路或天空"),
    ])
    func words(language: CatalogText.Language, all: String, withoutThePerson: String) throws {
        let whole: CatalogLine = try #require(Self.caption(.new))
        let two: CatalogLine = try #require(Self.caption(.new, parts: [.sky, .hill]))
        #expect(CatalogText.shared.words(whole, language) == all)
        #expect(CatalogText.shared.words(two, language) == withoutThePerson)
    }

    /// Its size under the grabber (`NotebookFont.context`), and alone on the first screen (`NotebookFont.lead`, the size of the headline's
    /// own line there: at the smaller one two of three first-time readers nearly missed it).
    static let sizes: [Double] = [14, 16.5]

    @Test("It is one line on the narrowest screen, 16 pt inside each edge, at both of its sizes and in both languages", arguments: sizes)
    func captionWidth(size: Double) throws {
        let face = try #require(FaceWidths(contentsOf: Self.regular))
        for parts in [ScenePart.allCases, [.sky, .hill]] {
            let line: CatalogLine = try #require(Self.caption(.new, parts: parts))
            for language in [CatalogText.Language.english, .chinese] {
                let words: String = CatalogText.shared.words(line, language)
                let width: Double = face.width(of: words, size: size)
                #expect(width <= 320 - 2 * 16, "\(words) at \(size) pt: \(width)")
                // What `SceneNotebookHandleTests` places on every screen.
                if language == .english, parts.count == 3 { #expect(abs(width - (size == 14 ? 185.9 : 219.1)) < 0.1, "\(width)") }
            }
        }
    }

    private static let regular: URL = {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return root.appendingPathComponent("Shared/Fonts/AlegreyaSans-Regular.ttf")
    }()
}
