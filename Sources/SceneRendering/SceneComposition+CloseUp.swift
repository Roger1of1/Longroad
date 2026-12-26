import Foundation
import SceneEngine

extension SceneComposition {
    /// The close-up of the person as he is: whole where he sits, else from the knees up in his body of today (`FigureBody.age`; nil and any
    /// other, the child's, whose drawings stand for them: `SceneFrameAge`).
    public static func closeUp(posture: Posture, bodyAge: String?) -> SceneComposition {
        switch posture {
        case .resting, .reading:
            return .closeSeated
        case .standing, .walking, .running:
            switch SceneFrameAge(bodyAge: bodyAge) {
            case .child: return .closeChild
            case .middle: return .closeMiddle
            case .old: return .closeOld
            }
        }
    }
}
