import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// When the widget's words stand after a touch (25 December 2026, D-UI-25; `WidgetTap`): one touch answers for ten seconds, a second one
/// meanwhile changes nothing, the hint goes after three, and what is stored.
@Suite("The touch on the Home Screen widget")
struct WidgetTapTests {

    private static let start = Fixture.at(hour: 10)

    /// The state after touches at these seconds after `start`.
    private static func touched(_ seconds: [TimeInterval], size: String = "small") -> WidgetTap? {
        var tap: WidgetTap?
        for second in seconds {
            tap = WidgetTap.touched(tap, size: size, at: start.addingTimeInterval(second)) ?? tap
        }
        return tap
    }

    @Test("The words stand ten seconds, on their own size; a second touch while they stand changes nothing")
    func theWordsStand() throws {
        let tap = try #require(Self.touched([0]))
        func stands(_ seconds: TimeInterval, size: String = "small") -> Bool {
            tap.stands(at: Self.start.addingTimeInterval(seconds), size: size)
        }
        #expect(stands(0) && stands(9.9))
        #expect(!stands(10))
        #expect(!stands(5, size: "medium"), "the other widget keeps its line")
        #expect(!stands(-1), "the phone's clock was set back")
        for second in [0.3, 2, 9.9] {
            #expect(WidgetTap.touched(tap, size: "small", at: Self.start.addingTimeInterval(second)) == nil, "\(second) s after the first touch")
        }
        #expect(Self.touched([0, 0.3, 2, 9.9]) == tap)
    }

    @Test("Afterwards the same touch answers again, and one on the other size at once")
    func again() {
        let later = Self.start.addingTimeInterval(10)
        #expect(Self.touched([0, 10]) == WidgetTap(size: "small", at: later, taught: 2))
        let other = WidgetTap.touched(Self.touched([0]), size: "medium", at: Self.start.addingTimeInterval(1))
        #expect(other == WidgetTap(size: "medium", at: Self.start.addingTimeInterval(1), taught: 2))
        // A touch stored in the future (the clock was set back) does not lock the widget.
        let before = WidgetTap.touched(Self.touched([0]), size: "small", at: Self.start.addingTimeInterval(-3_600))
        #expect(before?.at == Self.start.addingTimeInterval(-3_600))
    }

    @Test("The hint goes after three answered touches, whatever the size or the day, and stays away")
    func theHint() {
        #expect(WidgetTap.teaches(nil))
        #expect(WidgetTap.teaches(Self.touched([0])) && WidgetTap.teaches(Self.touched([0, 11])))
        #expect(WidgetTap.teaches(Self.touched([0, 1, 2, 3])), "touches that changed nothing teach nothing")
        let learned = Self.touched([0, 11, 5_000])
        #expect(!WidgetTap.teaches(learned))
        let nextDay = WidgetTap.touched(learned, size: "medium", at: Fixture.at(day: 1, hour: 9))
        #expect(nextDay?.taught == 3 && !WidgetTap.teaches(nextDay))
    }

    @Test("What the App Group keeps: the keys and units of version one, read back exactly")
    func theStoredValue() throws {
        let tap = WidgetTap(size: "small", at: Date(timeIntervalSince1970: 1_798_200_000.25), taught: 2)
        let data = try #require(tap.encoded())
        #expect(String(decoding: data, as: UTF8.self) == #"{"at":1798200000.25,"size":"small","taught":2}"#)
        #expect(WidgetTap.decoded(data) == tap)
        let defaults = Fixture.makeDefaults()
        #expect(WidgetTap.stored(in: defaults) == nil)
        WidgetTap.touch(size: "small", at: Self.start, in: defaults)
        #expect(WidgetTap.stored(in: defaults) == Self.touched([0]))
        #expect(defaults.data(forKey: "widget.tap") != nil)
        WidgetTap.touch(size: "small", at: Self.start.addingTimeInterval(1), in: defaults)
        #expect(WidgetTap.stored(in: defaults) == Self.touched([0]), "a second quick touch writes nothing")
    }

    @Test("A stored value that cannot be read counts as none, and the next touch replaces it")
    func aBrokenValue() {
        for broken in ["", "not json", "{}", #"{"at":"noon","size":"small","taught":1}"#, #"{"size":"small","taught":1}"#, "[1]"] {
            let defaults = Fixture.makeDefaults()
            defaults.set(Data(broken.utf8), forKey: WidgetCoreConstants.Defaults.tapKey)
            #expect(WidgetTap.stored(in: defaults) == nil, "\(broken)")
            WidgetTap.touch(size: "small", at: Self.start, in: defaults)
            #expect(WidgetTap.stored(in: defaults) == Self.touched([0]), "\(broken)")
        }
        let defaults = Fixture.makeDefaults()
        defaults.set("a string", forKey: WidgetCoreConstants.Defaults.tapKey)
        #expect(WidgetTap.stored(in: defaults) == nil)
    }
}
