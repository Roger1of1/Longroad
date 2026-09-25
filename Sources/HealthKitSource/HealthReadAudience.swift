import Foundation
import ModelEngine

/// 一个读项向谁申请（`HealthReadItem.audience`）。
public enum HealthReadAudience: String, Sendable, CaseIterable {
    /// 所有人：首启引导的那一张授权页。
    case everyone
    /// 只在档案为女性时申请。性别本身要先读（授权页之后），所以这类读项只能在知道性别之后再申请一次。
    /// 目前没有读项用它：生殖健康三类（避孕、妊娠、哺乳）推迟到 owner 批准（裁定 R-P7-G1），批准后它们用这一档。
    case femaleProfile

    /// 档案性别为 `sex` 时申不申请；性别未知（nil，还没读到或没填）只申请 `everyone`。
    public func includes(_ sex: Sex?) -> Bool {
        switch self {
        case .everyone: true
        case .femaleProfile: sex == .female
        }
    }
}
