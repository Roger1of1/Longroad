import Foundation

/// 场景屏叠层第 5 档「首跑」（阶段 6 裁定 R-P6-24）：两句定性的话，不给数字（无数字原则）；回填中那一句下面另有一条随回填填满的细线
///（A11，形状不是数字：`SceneScreenModel.backfillFill(under:)`、`BackfillFill`）。不点名设备（附录 C 裁定 R-P6-36：夜间来源可以是 WHOOP，
/// 也可以只是 Apple Watch）。首跑 = 还没有**已结算**的快照（例外 E3）。
public enum FirstRunStatus: Sendable, Equatable {
    /// 首次回填进行中（拉夜间数据、聚合健康数据、等全量重放）。
    case fetchingHistory
    /// 还没有已结算的快照，回填已完成（或不需要）、夜间来源已就绪：第一幅山坡要等明早的数据。
    case waitingForFirstScore
}
