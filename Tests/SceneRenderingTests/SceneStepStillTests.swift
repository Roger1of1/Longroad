import Foundation
import Testing
@testable import SceneRendering

/// Which drawing of his walk stands for the person in a small still (`SceneStepStill`).
@Suite("The person as a small still")
struct SceneStepStillTests {

    @Test("The walk itself is taken at every age, never the clip the child's day may open with")
    func theWalk() {
        #expect(SceneFrameAge.allCases.map(SceneStepStill.clip) == ["child.walk", "middle.walk", "old.walk"])
    }

    @Test("One step at every rate the walks are packed at: the sample's sixth, twentieth and twenty-fourth drawing")
    func oneStep() {
        #expect(SceneStepStill.frame(.child, of: 30) == 6 && SceneStepStill.frame(.child, of: 15) == 3)
        #expect(SceneStepStill.frame(.middle, of: 30) == 20 && SceneStepStill.frame(.middle, of: 15) == 10)
        #expect(SceneStepStill.frame(.old, of: 45) == 24)
    }

    @Test("Never past the last drawing, and the first of a walk with one or none", arguments: SceneFrameAge.allCases)
    func inside(age: SceneFrameAge) {
        for count in 1...90 {
            #expect((0..<count).contains(SceneStepStill.frame(age, of: count)))
        }
        #expect(SceneStepStill.frame(age, of: 0) == 0)
    }
}
