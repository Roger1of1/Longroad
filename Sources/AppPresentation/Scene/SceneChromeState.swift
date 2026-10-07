import Foundation

/// 场景屏叠层行此刻显示什么（阶段 6 第 3.3 节的表，裁定 R-P6-22）。由纯函数 `SceneChrome.resolve` 定，一次只有一档。
public enum SceneChromeState: Sendable, Equatable {
    /// 0：权益还没判定（本进程冷启动 ≤ 5 s，R-P6-23）。不显示任何提示、点按不开会话；画面按 App Group 的访问缓存预判：
    /// `drawsLastScene` 为假（缓存说锁定或没有缓存）画线稿，为真画最近的快照。
    case pendingEntitlement(drawsLastScene: Bool)
    /// 1：锁定（从没开始试用、试用已结束、购买已撤销）。**独占**：画线稿（绝不画上次的场景）+ 锁定叠层，以下全不显示；单击场景开付费墙。
    case locked(LockReason)
    /// 2：单击场景后的 1.5 秒取消窗（「再点一下取消」）。
    case pendingStart
    /// 3：临时提示（3 秒）。
    case notice(SceneNotice)
    /// 4：需要本人去设置处理的事（胶囊按钮）。
    case setup(SetupPrompt)
    /// 4½：试用最后 24 小时（第 13 节 Q5 推荐缺省 (b)）：一句，点按开付费墙。
    case trialEndingSoon
    /// 5：首跑（回填中 / 等明早第一张）。
    case firstRun(FirstRunStatus)
    /// 6：快照的字幕行（动作或系统状态句；后端按 app 语言渲染好的一句）。
    case subtitle(String)
    /// 7：空。
    case empty

    /// 锁定（独占的那一档）。
    public var isLocked: Bool {
        if case .locked = self { return true }
        return false
    }

    /// 权益还没判定。
    public var isPendingEntitlement: Bool {
        if case .pendingEntitlement = self { return true }
        return false
    }

    /// 画面能不能画最近的快照（与会话、年龄行）：锁定与「未判定且预判锁定」都不能（R-P5-B6「绝不显示上次的场景」、R-P6-23）。
    public var drawsLastScene: Bool {
        switch self {
        case .locked: false
        case .pendingEntitlement(let drawsLastScene): drawsLastScene
        case .pendingStart, .notice, .setup, .trialEndingSoon, .firstRun, .subtitle, .empty: true
        }
    }

    /// 场景上的交互（开会话、落点卡片、叠层行的提示）是否放出：只有权益已判定且放行时。进行中的会话面板不看它：锁定时照样可结束、
    /// 可自评（R-P6-9），只在未判定时不显示（`SceneScreenModel.panel(at:)`）。
    public var admitsInteraction: Bool {
        switch self {
        case .pendingEntitlement, .locked: false
        case .pendingStart, .notice, .setup, .trialEndingSoon, .firstRun, .subtitle, .empty: true
        }
    }
}
