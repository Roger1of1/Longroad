import Foundation
import VitalsCore

/// 识别状态 → 姿态（规格 10.4「识别状态 → 姿态」表）。纯函数，不读任何跨调用状态。
public enum PostureMapper {

    /// - Parameters:
    ///   - activity: `ActivityRecognizer.step` 算出的当前识别状态。
    ///   - stateDuration: 已在 `activity` 这一态里持续的时长（调用方用 `now - state.stateSince` 算好传入；
    ///     `stateSince` 为 nil 时传 0）。
    ///   - exerciseRecovery: 10.3 两过程模型的 E(t)（运动后回落项），无运动记录传 0。
    ///   - statusTier: 今晨四档状态（`AgeEngine.StatusItem.tier`）；线稿态或未评估传 nil，按不满足「今晨 Recover」处理。
    ///   - now: 当前时刻。
    ///   - habitualBedtime: 今日的 28 日中位入睡时刻（本地）；无数据传 nil，按不满足「已过入睡前 30 分钟」处理。
    ///   - session: 专注会话覆盖；非 nil 时忽略其余参数，直接按会话种类出姿态（规格「会话覆盖识别」）。
    public static func posture(
        activity: ActivityState,
        stateDuration: TimeInterval,
        exerciseRecovery e: Double,
        statusTier: StatusTier?,
        now: Date,
        habitualBedtime: Date?,
        session: SessionOverride?
    ) -> Posture {
        if let session {
            switch session {
            case .reading: return .reading
            case .walking: return .walking
            case .exercising: return .running
            }
        }

        switch activity {
        case .unknown:
            return .standing
        case .walking:
            return .walking
        case .exercising:
            return .running
        case .sedentary:
            guard stateDuration >= SceneConstants.Activity.PostureRule.standingBelowSedentary else {
                return .standing
            }
            if isResting(e: e, statusTier: statusTier, now: now, habitualBedtime: habitualBedtime) {
                return .resting
            }
            return .reading
        }
    }

    /// 静坐的三个「歇着」附加条件之一成立即可（规格 10.4，OR 关系）。
    private static func isResting(e: Double, statusTier: StatusTier?, now: Date, habitualBedtime: Date?) -> Bool {
        if e > SceneConstants.Activity.PostureRule.restingRecoveryThreshold { return true }
        if statusTier == .recover { return true }
        if let habitualBedtime,
           now >= habitualBedtime.addingTimeInterval(-SceneConstants.Activity.PostureRule.restingBeforeBedtime) {
            return true
        }
        return false
    }
}
