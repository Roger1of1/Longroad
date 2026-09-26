import Foundation
import VitalsCore

/// 显示档（裁定 R-P7-6）：画面用的那一档 = 持续档经三条规则——
/// 1. 「有点不对劲」= likely（红事件期，与急性推送同一件事）→ Recover。急性事件压过一切，与规格 6.5「急性层激活时固定为最低档」同向；
/// 2. 置信 low → 向 Steady 收一档：Go → Steady、Care → Steady；Recover 不动（它来自急性层，不因数据薄而放宽），Steady 本来就在中间；
/// 3. 「有点不对劲」= possible → 上限 Steady（不给 Go；Care、Recover 不动）。
///
/// 后两条只朝 Steady 收（显示档与持续档同侧或为 Steady）：把握低、可能不对劲时坡度变缓（用户需求 P0-2；Padilla 2021、
/// Joslyn & LeClerc 2012：表达不确定比给单值好），不把「数据薄」说成「状态差」。只动显示档：引擎档、动作的来源都不读它。
///
/// `adjustment`：显示档因哪条规则不等于持续档；没变为 nil。两条都能把 Go 收成 Steady 时记先列的 `lowConfidence`（R-P7-6 的次序）。
/// likely 把档改成 Recover 时记 `possibleOffSignal`——冻结的契约里只有两个 case，这个 case 读作「有点不对劲改了显示档」，
/// 分级看报告的 `offSignal.grade`（裁定 R-P7-E3）。纯函数。
public enum ReadinessPolicy {

    public static func displayTier(
        sustained: StatusTier, confidence: ConfidenceLevel?, offSignal: OffSignalGrade
    ) -> (tier: StatusTier, adjustment: DisplayAdjustment?) {
        if offSignal == .likely {
            return sustained == .recover ? (.recover, nil) : (.recover, .possibleOffSignal)
        }
        if confidence == .low {
            switch sustained {
            case .go, .care: return (.steady, .lowConfidence)
            case .steady, .recover: break
            }
        }
        if offSignal == .possible, sustained == .go {
            return (.steady, .possibleOffSignal)
        }
        return (sustained, nil)
    }
}
