import Foundation

extension SceneRenderingConstants {

    // MARK: - 规格 10.2 / 10.6「app 屏」：肢体动画的时钟（阶段 6 裁定 R-P6-6，美术接缝）

    /// app 满屏的肢体动画（规格 10.2「肢体动画只在 app 满屏那一屏」、10.6 app 屏）：渲染器在 `context.animatesLimbs` 时自己驱动。
    /// 相位 = (时刻 × 步频倍率 × 基准频率) mod 1；步频倍率是精神头的 `Spirit.cadenceScale`（规格 10.2 轴二表「步频」列）。
    /// 只影响 app 屏动画的快慢，不进任何数据（阶段 3 计划 Task 15 核心规则）。
    ///
    /// 阶段 6 Task 9 由 `AppCoreConstants.Animation` 原值迁入（数值、注释、裁定日期不变）；`LimbClock` 与迁移前的 `KeyframeClock`
    /// 逐位相同（`LimbClockTests` 的黄金值）。
    public enum Animation {
        /// 阶段 3 计划 Task 15 裁定值，规格未给：走路 1.0 Hz（一秒一个完整步态周期 = 两步，约 120 步/分，成人自在步频 100–120 步/分
        /// 的上沿）。（2026-09-23）
        public static let walkingHz: Double = 1.0
        /// 裁定值，规格未给：跑步 1.5 Hz（一周期两步，约 180 步/分，跑步常见步频）。（2026-09-23）
        public static let runningHz: Double = 1.5
        /// 裁定值，规格未给：翻书 0.25 Hz（四秒翻一页的节奏，只为「在动」，不表示阅读速度）。（2026-09-23）
        public static let readingHz: Double = 0.25
        /// 裁定值，规格未给：站着看路与歇着的呼吸帧 0.2 Hz（成人静息呼吸约 12 次/分）。（2026-09-23）
        public static let breathingHz: Double = 0.2
        /// 裁定值，规格未给：app 屏肢体动画的最短帧间隔 1/30 秒。最快的跑步 1.5 Hz × 1.10 一个周期约 0.6 秒、摊到 18 帧，
        /// 看起来连续；不跟 ProMotion 跑满 120 帧，省电。（2026-09-23）
        public static let minimumFrameInterval: Double = 1.0 / 30
        /// The shortest interval between two frames under Low Power Mode or when the device is seriously hot (`SceneEnergy`): twice
        /// Roger's cap's, 15 frames a second. Apple's Energy Efficiency Guide says to lower frame rates whenever possible, and 15 is
        /// one of the rates a ProMotion iPhone runs at. The motion is a function of time, so only how often it is sampled changes.
        /// Ruling value; the spec gives none (3 November 2026).
        public static let reducedFrameInterval: Double = 2 * minimumFrameInterval
        /// app 屏取语义参数的时刻表（`SceneSchedule`）里，快照转换时刻之间每隔多久再取一次（秒）。
        // 裁定值，规格未给：沿用改前 app 屏的两处「每分钟」（Reduce Motion 下的 `TimelineView(.everyMinute)` 与每 60 秒重读快照）：
        // 语义参数只在转换时刻变，每分钟一次只为兜住时刻表之外的时间依赖（会话兜底、没有快照时的会话姿态）。（2026-10-07）
        public static let parameterRefreshInterval: TimeInterval = 60
    }
}
