import AppPresentation
import Testing

/// Which page stands on the scene Home, and how one gives way to another (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2).
/// Pure: also built and run on Linux.
@Suite("The scene Home's page: the sample day until there is a picture of one's own")
struct SceneHomePageKindTests {

    private func kind(
        lookingAround: Bool = false, locked: Bool = false, known: Bool = true, fromSample: Bool = false, picture: Bool = false,
        session: Bool = false
    ) -> SceneHomePageKind {
        SceneHomePageKind.resolve(
            isLookingAround: lookingAround, isLocked: locked, isKnown: known, comesFromSample: fromSample, hasPicture: picture,
            isInSession: session
        )
    }

    @Test("Waiting for one's own picture: the sample stands once it is known that there is none")
    func waiting() {
        #expect(kind() == .sample)
        #expect(kind(known: false) == .own, "not known yet: nobody with pictures sees the sample flash by at a launch")
        #expect(kind(known: false, fromSample: true) == .sample, "after the first run it goes on: no empty page between Apple's sheet and Home")
    }

    @Test("Where the sample has been on screen, one's own picture, a session and the lock still win")
    func comingFromTheSample() {
        #expect(kind(fromSample: true, picture: true) == .own)
        #expect(kind(fromSample: true, session: true) == .own)
        #expect(kind(locked: true, fromSample: true) == .locked)
    }

    /// With a picture too, since 25 December 2026: until then one settled before "Look around first" was tapped stood in the sample's place.
    @Test("\"Look around first\": the sample stands from the first frame, locked or not, and also where there is a picture of one's own")
    func lookingAround() {
        for locked in [false, true] {
            for known in [false, true] {
                for picture in [false, true] {
                    #expect(
                        kind(lookingAround: true, locked: locked, known: known, picture: picture) == .sample,
                        "locked \(locked), known \(known), picture \(picture)"
                    )
                }
            }
        }
    }

    @Test("Without it a picture of one's own always wins over the sample")
    func ownPictureWins() {
        for fromSample in [false, true] {
            for session in [false, true] {
                #expect(kind(fromSample: fromSample, picture: true, session: session) == .own)
            }
        }
    }

    @Test("A focus session has the own page, with its entry and \"End focus\", also before the first picture")
    func sessionHasItsOwnPage() {
        #expect(kind(session: true) == .own)
        #expect(kind(lookingAround: true, session: true) == .own)
    }

    @Test("Locked: the locked page, as before, but for someone who only looks around")
    func locked() {
        #expect(kind(locked: true) == .locked)
        #expect(kind(locked: true, picture: true) == .locked)
        #expect(kind(locked: true, session: true) == .locked)
        #expect(kind(locked: true, known: false) == .locked)
    }

    @Test("The first picture of one's own comes out of the sample to be seen, and waits for an open sheet")
    func firstPictureIsRevealed() {
        let sample = SceneHomePageKind.sample
        #expect(sample.change(to: .own, hasPicture: true, isCovered: false) == .reveal)
        #expect(sample.change(to: .own, hasPicture: true, isCovered: true) == nil)
        #expect(sample.change(to: .locked, hasPicture: true, isCovered: false) == .reveal)
        #expect(sample.change(to: .locked, hasPicture: true, isCovered: true) == nil)
    }

    @Test("Every other coming and going of the sample is quick, and waits for nothing: a session's page has \"End focus\"")
    func otherChangesAreQuick() {
        for covered in [false, true] {
            for page in [SceneHomePageKind.own, .locked] {
                #expect(SceneHomePageKind.sample.change(to: page, hasPicture: false, isCovered: covered) == .fade)
                for picture in [false, true] {
                    #expect(page.change(to: .sample, hasPicture: picture, isCovered: covered) == .fade)
                }
            }
        }
    }

    @Test("Without the sample nothing is new: a lock comes and goes at once, and a page that stays does not change")
    func withoutTheSample() {
        for covered in [false, true] {
            for picture in [false, true] {
                #expect(SceneHomePageKind.own.change(to: .locked, hasPicture: picture, isCovered: covered) == .cut)
                #expect(SceneHomePageKind.locked.change(to: .own, hasPicture: picture, isCovered: covered) == .cut)
                for page in [SceneHomePageKind.own, .sample, .locked] {
                    #expect(page.change(to: page, hasPicture: picture, isCovered: covered) == nil)
                }
            }
        }
    }
}
