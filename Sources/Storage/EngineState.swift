import Foundation
import SwiftData

/// 当前布局的 `EngineStateRecord` = V2 的嵌套类。
///
/// 全仓其它地方（`VitalsStore`、测试、Task 17 / 18）都用这个别名，不直接写
/// `VitalsSchema.V2.EngineStateRecord`。加 V3 时：在 `V3` 里嵌套新类、把这个别名
/// 指过去、V2 的类冻结不动——V1 → V2 就是这么做的。
public typealias EngineStateRecord = VitalsSchema.V2.EngineStateRecord

extension VitalsSchema.V2 {
    /// 第二层：引擎状态。V2 布局（8 列）。
    ///
    /// **为什么嵌套在 `V2` 里而不是顶层类**（R-15-1，控制者 2026-09-14 实测）：同一个
    /// `@Model` 类在 V1 与 V2 的 `models` 里都列会抛 `NSInvalidArgumentException:
    /// Duplicate version checksums detected`，未捕获，app 启动即崩。所以每个版本各自
    /// 嵌套一个同名类，SwiftData 的实体名取类的简单名（都是 `EngineStateRecord`），
    /// 磁盘上的实体才对得上；V1 的冻结布局在 `VitalsSchema.V1.EngineStateRecord`
    /// （`EngineStateRecordV1.swift`）。
    ///
    /// **V2 起（阶段 2 计划「命名与版本」表）多一列 `payload`**：
    /// `featureKey == snapshotFeatureKey`（`"_snapshot"`）的那一行把 `ModelEngine` 的
    /// `EngineSnapshot` 整体存成 JSON 放在 `payload` 里。Storage 不 import ModelEngine，
    /// 这里的 `payload` 是不透明字节，编解码是 Ingestion 层 `EngineService` 的事。
    ///
    /// **遗留列**（R-15-2）：`mean` / `covariance` / `degreesOfFreedom` / `scale` 是阶段 1
    /// 按规格 11.1「每特征的 (m, C, n, S) 以 `[Double]` 存」设计的每特征一行布局。
    /// 阶段 2 起引擎状态整体进 `payload`，这四列不再写、对快照行保持默认值；不删列，
    /// 因为轻量迁移删列会丢 V1 的数据且毫无收益。
    ///
    /// 快照行的 `updatedAt` 是**最后处理的周期开始时刻**（不是写入时刻），这样
    /// `VitalsStore.invalidateDerivedState(fromCycleStart:)` 按 `updatedAt >= 起点` 作废时，
    /// 覆盖到该周期的快照会一并删掉、早于起点的快照保留。以后若写每特征行，
    /// `updatedAt` 必须遵守同一约定。
    @Model
    public final class EngineStateRecord {
        /// 引擎快照那一行的 `featureKey`。下划线开头，避免与任何 `FeatureKey.rawValue` 撞名。
        public static let snapshotFeatureKey = "_snapshot"

        /// 「WHOOP 需要重新授权」标志的状态行（审查第三步 S1 第 4 条）。`payload` = `Bool` 的 JSON（`true` / `false`），
        /// `updatedAt` = `Date.distantPast`（不是周期状态，`invalidateDerivedState` 永远删不到它）。
        ///
        /// 它是事件表里「最近一条 `EventLogEntry.whoopReauthKey` 的 degraded 事件」的**缓存**，真相仍在事件表：
        /// - 写：编排器在标志翻转时先落 degraded 事件（复盘用）、再写这一行；
        /// - 失效：任何路径往事件表里加进这个 key 的 degraded 事件（`appendEvents`、`importEnvelope`）都在同一次 `save()` 里删掉
        ///   这一行——绕过编排器直接写事件的调用方（测试、将来的别处）不会让它读到过期值；
        /// - 读：`VitalsStore` / `ReadOnlyVitalsStore` 的 `whoopReauthorizationNeeded()` 先取这一行（fetchLimit 1）；没有这一行
        ///   （旧库、刚被失效）时回退一次事件扫描——可写的 `VitalsStore` 顺手把结果写成这一行（迁移式自愈），只读的 widget 进程不写。
        public static let whoopReauthFeatureKey = "_whoopReauth"

        /// 特征键，如 "lnRMSSD"、"sleepRHR"、"steps"；或 `snapshotFeatureKey`。
        public var featureKey: String = ""
        /// 产出这一行的引擎版本（`ModelEngine.version`）。快照的版本与当前引擎不等时整段重放。
        public var engineVersion: String = ""
        /// 遗留列：后验均值 m。阶段 2 不再写。
        public var mean: [Double] = []
        /// 遗留列：后验协方差 C，按行优先扁平化。阶段 2 不再写。
        public var covariance: [Double] = []
        /// 遗留列：观测方差的自由度 n。阶段 2 不再写。
        public var degreesOfFreedom: Double = 0
        /// 遗留列：观测方差的尺度 S。阶段 2 不再写。
        public var scale: Double = 0
        /// 这一行覆盖到的周期开始时刻。`invalidateDerivedState(fromCycleStart:)` 按它删。
        public var updatedAt: Date = Date(timeIntervalSince1970: 0)
        /// V2 新增：结构化负载（JSON）。快照行放 `EngineSnapshot`；其它行为空。
        /// 必须有默认值，轻量迁移才能给 V1 的旧行补上这一列（补成空 `Data()`）。
        public var payload: Data = Data()

        public init(
            featureKey: String = "", engineVersion: String = "",
            mean: [Double] = [], covariance: [Double] = [],
            degreesOfFreedom: Double = 0, scale: Double = 0,
            updatedAt: Date = Date(timeIntervalSince1970: 0),
            payload: Data = Data()
        ) {
            self.featureKey = featureKey
            self.engineVersion = engineVersion
            self.mean = mean
            self.covariance = covariance
            self.degreesOfFreedom = degreesOfFreedom
            self.scale = scale
            self.updatedAt = updatedAt
            self.payload = payload
        }
    }
}
