import Foundation

/// 坡度档滞回的持续带位置（阶段 7 Task 16，裁定 R-P7-26、R-P7-H1）。存在 `SWCState.sustained`，随快照持久化：
/// 全量重放、逐日推进与检查点续跑逐位相同。
///
/// 规则（m、n 见 `SustainedBandSettings`；C = 带中心，w = 半宽，x = 7 日均值，都取当天 `SWCBand` 刚算出的值）：
/// - 外沿：x > C + w(1 + m) 越过上沿外 m 个半宽，x < C − w(1 + m) 越过下沿外 m 个半宽；
///   内沿：C − w(1 − m) ≤ x（从带下回来）、x ≤ C + w(1 − m)（从带上回来）是进到带沿内 m 个半宽。
/// - 当前 `within`：越过某一外沿的日子是那一侧的候选；同一候选连续 n 个可评估日 → 换档；其余日子清掉候选。
/// - 当前 `below`（`above` 对称）：进到下内沿以内的日子都是「回带内」的候选日；其中同时越过上外沿的尾段另记
///   `pendingFartherDays`。尾段满 n 日 → 直接换到 `above`（逐日带位置本身也连着 n 日在带上）；否则候选日满 n 日 → 换到 `within`，
///   尾段日数带进下一档当作「带上」候选的连续日数。没进到内沿 → 清掉候选。
///   这样换档只落在「最近 n 个可评估日都达到了」的那一档：逐日带位置从带下经带内到带上时，持续带也经过带内，
///   滞回自己不会造出「Care 直接跳 Go」（裁定 R-P7-H1）。
/// - 不可评估日（带未建立、7 日均值不可算、SWC 层未激活）不调 `advance`：不推进也不清零。带重建（硬件更换）与冷启动重置把整个
///  `SWCState` 换成初值，持续带随之回到 `within`、候选清空。
/// - `(m, n) = (0, 1)`：外沿与内沿都等于带沿，每天都直接换到当天的逐日带位置——与 2.12.0 的 `band` 逐日相同（比较用同一个浮点式子）。
public struct SustainedBandState: Sendable, Equatable, Codable {
    /// 当前的持续带位置：`within`、`below` 或 `above`（从不是 `unavailable`）。
    public var current: BandPosition
    /// 候选位置；nil = 没有候选。当前在带外时只可能是 `within`（回带内），当前在带内时是 `below` 或 `above`。
    public var pendingPosition: BandPosition?
    /// 候选已连续成立的可评估日数（没有候选时 0）。
    public var pendingDays: Int
    /// 当前在带外、候选为带内时：候选日的尾段里同时越过**对侧**外沿的连续日数（≤ `pendingDays`）；其余情形 0。
    /// 计划 T16 的接口草图只列了前三个字段，这一个是 R-P7-H1 的「按方向累计」要的记忆（裁定 R-P7-H1）。
    public var pendingFartherDays: Int

    public init(current: BandPosition, pendingPosition: BandPosition? = nil, pendingDays: Int = 0, pendingFartherDays: Int = 0) {
        self.current = current
        self.pendingPosition = pendingPosition
        self.pendingDays = pendingDays
        self.pendingFartherDays = pendingFartherDays
    }

    /// 初值与重置值：带内、没有候选。
    public static let initial = SustainedBandState(current: .within)

    /// 一个可评估日：按当天的 7 日均值、带中心与半宽推进，返回推进后的持续带位置。纯函数（只改 self）。
    @discardableResult
    public mutating func advance(
        rolling7Mean x: Double, center: Double, halfWidth: Double, settings: SustainedBandSettings
    ) -> BandPosition {
        let m = settings.marginHalfWidths
        let n = settings.requiredEvaluableDays
        // m = 0 时 halfWidth × 1 与 halfWidth 逐位相同，四条沿与 `SWCBand.bandPosition` 的 center ± halfWidth 同一个浮点值。
        let outer = halfWidth * (1 + m)
        let inner = halfWidth * (1 - m)
        let upperOuter = center + outer
        let lowerOuter = center - outer
        let upperInner = center + inner
        let lowerInner = center - inner

        switch current {
        case .below:
            // 回带内：进到下沿内 m 个半宽；越过上沿外 m 个半宽的日子另记尾段。
            stepFromOutside(entered: x >= lowerInner, farther: x > upperOuter, fartherPosition: .above, requiredDays: n)
        case .above:
            stepFromOutside(entered: x <= upperInner, farther: x < lowerOuter, fartherPosition: .below, requiredDays: n)
        case .within, .unavailable:
            // `unavailable` 不会是持续带位置（只在解码了坏数据时出现）：按初值处理。
            if current == .unavailable {
                self = .initial
            }
            let candidate: BandPosition? = x > upperOuter ? .above : (x < lowerOuter ? .below : nil)
            guard let candidate else {
                clearPending()
                return current
            }
            pendingDays = pendingPosition == candidate ? pendingDays + 1 : 1
            pendingPosition = candidate
            pendingFartherDays = 0
            if pendingDays >= n {
                current = candidate
                clearPending()
            }
        }
        return current
    }

    /// 当前在带外的一步（见类型注释）。
    private mutating func stepFromOutside(entered: Bool, farther: Bool, fartherPosition: BandPosition, requiredDays n: Int) {
        guard entered else {
            clearPending()
            return
        }
        pendingDays = pendingPosition == .within ? pendingDays + 1 : 1
        pendingPosition = .within
        pendingFartherDays = farther ? pendingFartherDays + 1 : 0
        if pendingFartherDays >= n {
            current = fartherPosition
            clearPending()
        } else if pendingDays >= n {
            current = .within
            let carried = pendingFartherDays
            clearPending()
            if carried > 0 {
                // 尾段已越过对侧外沿的日子，就是带内出发时那一侧候选的连续日数。
                pendingPosition = fartherPosition
                pendingDays = carried
            }
        }
    }

    private mutating func clearPending() {
        pendingPosition = nil
        pendingDays = 0
        pendingFartherDays = 0
    }
}
