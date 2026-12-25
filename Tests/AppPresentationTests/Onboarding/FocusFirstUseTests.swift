import FocusSession
import Foundation
import Testing
@testable import AppPresentation

/// Focus is taught at its first use (U-10). Pure: also built and run on Linux.
@Suite("FocusFirstUse: focus is taught until the first walk has begun")
struct FocusFirstUseTests {

    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// A reading session: 25 minutes reading, 5 walking, 25 reading.
    static func session(endedAfterMinutes ended: Double? = nil) -> FocusSessionState {
        let minute: TimeInterval = 60
        let segments: [Segment] = [
            Segment(kind: .reading, start: start, end: start.addingTimeInterval(25 * minute)),
            Segment(kind: .walking, start: start.addingTimeInterval(25 * minute), end: start.addingTimeInterval(30 * minute)),
            Segment(kind: .reading, start: start.addingTimeInterval(30 * minute), end: start.addingTimeInterval(55 * minute)),
        ]
        return FocusSessionState(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, kind: .reading, start: start,
            rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 5), statusTier: nil, plannedSegments: segments,
            end: ended.map { start.addingTimeInterval($0 * minute) }
        )
    }

    @Test("The walk has begun at its start, not before; a session ended before it never reached it")
    func walkHasBegun() {
        #expect(!FocusFirstUse.walkHasBegun(Self.session(), at: Self.start.addingTimeInterval(24 * 60)))
        #expect(FocusFirstUse.walkHasBegun(Self.session(), at: Self.start.addingTimeInterval(25 * 60)))
        #expect(FocusFirstUse.walkHasBegun(Self.session(), at: Self.start.addingTimeInterval(40 * 60)))
        #expect(!FocusFirstUse.walkHasBegun(Self.session(endedAfterMinutes: 10), at: Self.start.addingTimeInterval(40 * 60)))
        #expect(FocusFirstUse.walkHasBegun(Self.session(endedAfterMinutes: 27), at: Self.start.addingTimeInterval(40 * 60)))
    }

    @Test("The lines show on a reading stretch until focus has been taught")
    func lines() {
        #expect(FocusFirstUse.showsLines(introduced: false, onReadingStretch: true))
        #expect(!FocusFirstUse.showsLines(introduced: false, onReadingStretch: false))
        #expect(!FocusFirstUse.showsLines(introduced: true, onReadingStretch: true))
    }

    @Test("\"Remind me then\" stands beside a walk that is ahead, until one has begun or notifications have been asked for")
    func reminder() {
        #expect(FocusFirstUse.offersReminder(introduced: false, nextWalkMinutes: 5, notificationsRequested: false))
        #expect(!FocusFirstUse.offersReminder(introduced: false, nextWalkMinutes: 5, notificationsRequested: true), "asked once")
        #expect(!FocusFirstUse.offersReminder(introduced: false, nextWalkMinutes: nil, notificationsRequested: false), "nothing to say")
        #expect(!FocusFirstUse.offersReminder(introduced: true, nextWalkMinutes: 5, notificationsRequested: false), "focus is known")
    }
}
