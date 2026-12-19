import Foundation
import Testing
@testable import AppPresentation

/// The first painted picture blooms in session, and nowhere else (UI plan lane 3 part 2). Pure: also built and run on Linux.
@Suite("The first paint blooms in session only")
struct FirstPaintBloomTests {
    private typealias Opening = NotebookMotion.Opening
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func blooms(
        was: Bool?, paints: Bool, active: Bool = true, openingEndsAgo: TimeInterval? = 10, activeAgo: TimeInterval? = 60
    ) -> Bool {
        Opening.paintBlooms(
            wasPainting: was, paints: paints, isActive: active,
            openingEndsAt: openingEndsAgo.map { now.addingTimeInterval(-$0) },
            activeSince: activeAgo.map { now.addingTimeInterval(-$0) }, now: now
        )
    }

    @Test("Sketch to paint while the page is on screen, after the opening: it blooms")
    func sketchToPaint() {
        #expect(blooms(was: false, paints: true))
    }

    @Test("Only that direction: paint to sketch, paint to paint, sketch to sketch and a first picture do not move")
    func otherChanges() {
        #expect(!blooms(was: true, paints: false))
        #expect(!blooms(was: true, paints: true))
        #expect(!blooms(was: false, paints: false))
        #expect(!blooms(was: nil, paints: true))
    }

    @Test("A cold launch keeps its own opening: no bloom before it has begun or while it plays")
    func duringTheOpening() {
        #expect(!blooms(was: false, paints: true, openingEndsAgo: nil))
        #expect(!blooms(was: false, paints: true, openingEndsAgo: -0.5))
        #expect(blooms(was: false, paints: true, openingEndsAgo: 0))
    }

    @Test("In the background, and just back from it, the picture is simply there")
    func background() {
        #expect(!blooms(was: false, paints: true, active: false))
        #expect(!blooms(was: false, paints: true, activeAgo: nil))
        #expect(!blooms(was: false, paints: true, activeAgo: Opening.longestWait / 2))
        #expect(blooms(was: false, paints: true, activeAgo: Opening.longestWait))
    }
}
