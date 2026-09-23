import FocusSession
import SceneEngine

extension SessionOverride {
    /// 会话此刻的相 → 场景的会话覆盖（读段读书、走动段走、运动跑）；已结束为 nil（交还活动识别）。
    /// 场景快照的合成（`SceneService`）与没有快照时的 app 屏（`SceneScreenFrame.noDataParameters`）共用。
    init?(phase: FocusPhase) {
        switch phase {
        case .reading: self = .reading
        case .walking: self = .walking
        case .exercising: self = .exercising
        case .ended: return nil
        }
    }
}
