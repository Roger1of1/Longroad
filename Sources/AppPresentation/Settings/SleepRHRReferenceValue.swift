import AgeEngine
import Foundation

/// 设置「You」页睡眠 RHR 参照点那一行此刻的值（规格 16 第 4 条；D-UI-10 第 13 条）：本人改过的（四舍五入到整数），否则按性别的规格参照
///（`AgeParameters.Metric.SleepRHR`，男 60 / 女 64 bpm）；性别没读过或健康 app 里没填时没有值（那一行只留「default」小注）。
public enum SleepRHRReferenceValue {
    public static func bpm(override: Double?, sex: ProfileFactsDisplay.Fact<ProfileFactsDisplay.BiologicalSex>) -> Int? {
        if let override { return Int(override.rounded()) }
        switch sex {
        case .value(.male): return Int(AgeParameters.Metric.SleepRHR.referenceMale)
        case .value(.female): return Int(AgeParameters.Metric.SleepRHR.referenceFemale)
        case .notRead, .missing: return nil
        }
    }
}
