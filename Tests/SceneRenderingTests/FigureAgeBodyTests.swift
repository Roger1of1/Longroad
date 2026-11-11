import FigureRig
import Foundation
import Testing
import VitalsCore
@testable import SceneRendering

/// The day's age to a painted body (the daily age's phase 2): one mapping from the level to the catalog's age, the family's body at
/// that age or its nearest, the reference when only the reference is painted; and the beta preview's day-scoped override, drawn and
/// never recorded.
@Suite("The day's age to a body, and the preview's override")
struct FigureAgeBodyTests {

    @Test("The mapping: child → child, middle → middle, old → old (the catalog's own scale)")
    func mapping() {
        #expect(FigureAge(level: .child) == .child)
        #expect(FigureAge(level: .middle) == .middle)
        #expect(FigureAge(level: .old) == .old)
        #expect(SceneFigureBody.defaultFamily == FigureBodyCatalog.referenceFamily)
    }

    @Test("Only the reference painted: every level, and no level, draws the reference (nil)")
    func referenceOnly() {
        for level in [FigureAgeLevel?.none] + FigureAgeLevel.allCases.map(Optional.some) {
            #expect(SceneFigureBody.resolved(family: "first", level: level, catalog: .reference) == nil, "\(String(describing: level))")
            #expect(SceneFigureBody.resolved(family: "woman", level: level, catalog: .reference) == nil, "\(String(describing: level))")
        }
    }

    @Test("A catalog with an older man: old days draw him; middle days the nearest (the younger of two as near); child days the reference")
    func olderManPainted() {
        let catalog = FigureBodyCatalog([FigureBodyCatalog.Entry(id: "old", family: "first", age: .old)])
        #expect(catalog.resolve(family: "first", age: FigureAge(level: .old)).id == "old")
        #expect(catalog.resolve(family: "first", age: FigureAge(level: .middle)) == FigureBodyCatalog.referenceEntry)
        #expect(catalog.resolve(family: "first", age: FigureAge(level: .child)) == FigureBodyCatalog.referenceEntry)
        // An id the bundle does not hold whole draws the reference.
        let missing = FigureBodyCatalog([FigureBodyCatalog.Entry(id: "nobody", family: "first", age: .old)])
        #expect(SceneFigureBody.resolved(family: "first", level: .old, catalog: missing) == nil)
    }

    @Test("The shipped catalog: an old-timer's day draws the older man with his cane, a grown-up's day the grown-up in his coat, a child's day the reference")
    func shippedAges() throws {
        let old = try #require(SceneFigureBody.resolved(family: "first", level: .old))
        #expect(old.body.id == "old" && old.isComplete && old.body.imageKeys.contains("cane"))
        #expect(SceneFigureBody.resolved(family: "first", level: .old)?.body === old.body, "loaded once")
        let grownUp = try #require(SceneFigureBody.resolved(family: "first", level: .middle))
        #expect(grownUp.body.id == "middle" && grownUp.isComplete && grownUp.body.imageKeys.contains("skirt"))
        #expect(SceneFigureBody.resolved(family: "first", level: .child) == nil)
        #expect(SceneFigureBody.resolved(family: "first", level: nil) == nil)
    }

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 3_600) ?? .gmt
        return calendar
    }()

    @Test("The preview's override: drawn on the day it was chosen, the recorded age again the next day; a sketch keeps the reference")
    func overrideHoldsForTheDay() throws {
        let chosenAt = Date(timeIntervalSince1970: 1_794_384_000)  // 11 November 2026, 09:00 at +01:00
        let override = FigureAgeOverride(level: .old, chosenAt: chosenAt, calendar: Self.calendar)
        #expect(override.day == 20_261_111)
        let evening = chosenAt.addingTimeInterval(13 * 3_600)
        let nextMorning = chosenAt.addingTimeInterval(16 * 3_600)
        #expect(FigureAgeOverride.drawn(recorded: .child, override: override, sketched: false, at: evening, calendar: Self.calendar) == .old)
        #expect(FigureAgeOverride.drawn(recorded: nil, override: override, sketched: false, at: evening, calendar: Self.calendar) == .old)
        #expect(FigureAgeOverride.drawn(recorded: .child, override: override, sketched: false, at: nextMorning, calendar: Self.calendar) == .child)
        #expect(FigureAgeOverride.drawn(recorded: .child, override: override, sketched: true, at: evening, calendar: Self.calendar) == nil)
        #expect(FigureAgeOverride.drawn(recorded: .middle, override: nil, sketched: false, at: evening, calendar: Self.calendar) == .middle)
        // The stored form round-trips; anything else reads as none.
        #expect(FigureAgeOverride.decoded(override.encoded()) == override)
        #expect(FigureAgeOverride.decoded(Data("{}".utf8)) == nil && FigureAgeOverride.decoded(nil) == nil)
    }
}
