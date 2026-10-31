import Foundation

extension AppCoreConstants {

    // MARK: - 触发流水线的代际闸（阶段 4b 收口尾项）

    /// 档案重建时新旧两代触发中枢的交接（`PipelineGate`）。
    public enum Pipeline {
        /// 新一代的流水线等旧一代在飞的流水线（含它限时后仍在跑的结算、回填与动作一步）交还通行证的上限（秒）；到时不再等旧一代，
        /// 记一条 notice 照常往下走（退回重建之前的行为：两代可能重叠）。
        // 裁定值，规格未给：一次正常的流水线（WHOOP 3–4 个请求、引擎从检查点续跑、场景刷新）是几秒，档案变了之后的全量重放在几秒量级；
        // 30 s 是它的数倍，又盖住一个慢网络请求的常见耗时。更长只会让「旧一代挂住」时新一代的第一次结算（前台的屏、BG 的窗口）
        // 跟着等更久；更短则让首次回填（几十秒的 WHOOP 分页）进行中改设置时，新一代更早与旧一代的回填重放重叠。
        // 重叠的后果是暂时的：旧档案的快照被新引擎下一次运行认出（档案不同 → 全量重放），当天的结算要等下一次来源变化或次日。
        public static let handoverTimeout: TimeInterval = 30

        /// Ruled value, the spec gives none (31 October 2026): how long a time-zone swap waits for the pipelines in flight
        /// (`PipelineGate.performLocalMaintenance(waitingAtMost:)`; the composition root's `adoptTimeZoneIfChanged`). Every entry
        /// is refused while it waits, and the foreground trigger waits behind it, so it is far below `handoverTimeout`: long enough
        /// for a scene-only refresh in flight (local reads, under a second), short of a pipeline held across a suspension. Still
        /// busy: the swap is deferred until the gate is idle. In a background refresh it waits at most what leaves the settlement
        /// its full `Background.networkTimeout` before the deadline.
        public static let timeZoneSwapWait: TimeInterval = 3

        /// App Group key (29 October 2026): the raw ID of the last cycle whose post-settlement steps ran to the end (`TriggerHub`, type
        /// doc "Follow-ups after a lost settlement"). Device-local, not in the backup (`AppStateBackup`).
        public static let followUpsDoneDefaultsKey = "pipeline.followUpsDone"
    }
}
