import AppCore
import Foundation
import Ingestion
import VitalsCore

/// `SceneChrome.resolve` 的输入（阶段 6 第 3.3 节）：场景屏叠层行要看的全部事实，纯值。`SceneScreenModel` 每次从端口与自身状态现取。
public struct SceneChromeInputs: Sendable, Equatable {
    /// 本进程最近一次判定的权益；nil = 还没判定（R-P6-23）。
    public var entitlement: EntitlementState?
    /// App Group 访问缓存此刻的判读（只在 `entitlement` 为 nil 时用来预判画面）；没有缓存为 nil。
    public var cachedEntitlement: EntitlementState?
    /// 此刻（试用将尽的判定用）。
    public var now: Date
    /// 还在 3 秒内的临时提示。
    public var notice: SceneNotice?
    public var whoopState: WhoopConnectionState
    /// 组合根此刻生效的夜间来源（附录 C 裁定 R-P6-36 / R-P6-38，取 `WhoopConnectionPort.nightSource`）：只戴 Apple Watch 时
    /// 不提示连接或重连 WHOOP，首跑也不等 WHOOP 连上。
    public var nightSource: NightSource
    /// 读过档案、但缺生日或性别。
    public var needsProfile: Bool
    /// 首次回填走到哪一步；还没判定为 nil。
    public var backfillPhase: BackfillProgress.Phase?
    /// 库里有**已结算**的场景快照（最新一行不是 T36 那种「还没有结算」时写的；例外 E3）。没有快照、或只有未结算的快照为 false。
    public var hasSettledSnapshot: Bool
    /// The store has been asked for the picture once (`SceneScreenModel.hasReadPicture`): before that an absent one means "not read yet",
    /// and nobody is told that their first one is on its way.
    public var hasReadPicture: Bool
    /// 快照此刻的字幕行（`SceneTimelineBuilder` 在 `now` 的那一句，含 20:00 晚间条目）；没有为 ""。
    public var subtitle: String

    public init(
        entitlement: EntitlementState?,
        cachedEntitlement: EntitlementState?,
        now: Date,
        notice: SceneNotice?,
        whoopState: WhoopConnectionState,
        nightSource: NightSource,
        needsProfile: Bool,
        backfillPhase: BackfillProgress.Phase?,
        hasSettledSnapshot: Bool,
        hasReadPicture: Bool,
        subtitle: String
    ) {
        self.entitlement = entitlement
        self.cachedEntitlement = cachedEntitlement
        self.now = now
        self.notice = notice
        self.whoopState = whoopState
        self.nightSource = nightSource
        self.needsProfile = needsProfile
        self.backfillPhase = backfillPhase
        self.hasSettledSnapshot = hasSettledSnapshot
        self.hasReadPicture = hasReadPicture
        self.subtitle = subtitle
    }
}
