import Foundation
import VitalsCore

/// 今晨状态四档 → 精神头（规格 10.2 轴二表）。与坡度来自同一个档位：坡度画的是路，精神头画的是人。
public enum SpiritMapper {

    /// nil（状态档缺失：PENDING / UNSCORABLE / TRAVEL 未评估）→ Steady。
    public static func spirit(for tier: StatusTier?) -> Spirit {
        switch tier {
        case .go: SceneConstants.Scene.SpiritByTier.go
        case .steady, nil: SceneConstants.Scene.SpiritByTier.steady
        case .care: SceneConstants.Scene.SpiritByTier.care
        case .recover: SceneConstants.Scene.SpiritByTier.recover
        }
    }
}
