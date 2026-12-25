import AppPresentation
import Testing

/// Which page stands on the scene Home (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.2). Pure: also built and run on Linux.
@Suite("The scene Home's page: the sample day until there is a picture of one's own")
struct SceneHomePageKindTests {

    private func kind(
        lookingAround: Bool = false, locked: Bool = false, read: Bool = true, picture: Bool = false, session: Bool = false
    ) -> SceneHomePageKind {
        SceneHomePageKind.resolve(
            isLookingAround: lookingAround, isLocked: locked, hasReadPicture: read, hasPicture: picture, isInSession: session
        )
    }

    @Test("Waiting for one's own picture: the sample stands once the store has said that there is none")
    func waiting() {
        #expect(kind() == .sample)
        #expect(kind(read: false) == .own, "not known yet: nobody with pictures sees the sample flash by at a launch")
    }

    @Test("\"Look around first\": the sample stands from the first frame, locked or not")
    func lookingAround() {
        for locked in [false, true] {
            for read in [false, true] {
                #expect(kind(lookingAround: true, locked: locked, read: read) == .sample, "locked \(locked), read \(read)")
            }
        }
    }

    @Test("A picture of one's own always wins over the sample, whatever was said about Health")
    func ownPictureWins() {
        for lookingAround in [false, true] {
            for session in [false, true] {
                #expect(kind(lookingAround: lookingAround, picture: true, session: session) == .own)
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
        #expect(kind(locked: true, read: false) == .locked)
    }
}
