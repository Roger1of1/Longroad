import Foundation
import SwiftData

/// The current `EngineStateRecord`: the class nested in `VitalsSchema.V5`.
///
/// Code everywhere uses this alias, never `VitalsSchema.V5.EngineStateRecord`. The 4.0.0 class it replaced stays frozen in
/// `VitalsSchema.V2` (`EngineStateRecordV4.swift`) for the migration from V4.
public typealias EngineStateRecord = VitalsSchema.V5.EngineStateRecord

extension VitalsSchema.V5 {
    /// 第二层：引擎状态（8 列）。
    ///
    /// **V2 起（阶段 2 计划「命名与版本」表）多一列 `payload`**：
    /// `featureKey == snapshotFeatureKey`（`"_snapshot"`）的那一行把 `ModelEngine` 的
    /// `EngineSnapshot` 整体存成 JSON 放在 `payload` 里。Storage 不 import ModelEngine，
    /// 这里的 `payload` 是不透明字节，编解码是 Ingestion 层 `EngineService` 的事。
    ///
    /// **遗留列**（R-15-2）：`mean` / `covariance` / `degreesOfFreedom` / `scale` 是阶段 1
    /// 按规格 11.1「每特征的 (m, C, n, S) 以 `[Double]` 存」设计的每特征一行布局。
    /// 阶段 2 起引擎状态整体进 `payload`，这四列不再写、对快照行保持默认值。
    ///
    /// Schema 5.0.0: the 8 columns of 4.0.0 (`VitalsSchema.V2.EngineStateRecord`) with one change (owner decision 10, research
    /// ST-1): `mean` and `covariance` are stored as explicit `Data`, `meanPayload` and `covariancePayload` (`ArrayColumnCoding`,
    /// little-endian Float64), instead of `[Double]` columns that SwiftData maps as transformable. `mean` and `covariance` read
    /// and write them as before; they are not columns. `SchemaV5Tests` pins the layout.
    ///
    /// `updatedAt` convention: on cycle state (the snapshot, the checkpoints) it is the start of the last cycle the row
    /// covers, not the write time; rows that are not cycle state (the reauthorization flag, the calibration memo, the
    /// backfill progress, the holiday table) use `Date.distantPast`. Rows on disk follow it; new rows must too.
    @Model
    public final class EngineStateRecord {
        /// 引擎快照那一行的 `featureKey`。下划线开头，避免与任何 `FeatureKey.rawValue` 撞名。
        public static let snapshotFeatureKey = "_snapshot"

        /// 「WHOOP 需要重新授权」标志的状态行（审查第三步 S1 第 4 条）。`payload` = `Bool` 的 JSON（`true` / `false`），
        /// `updatedAt` = `Date.distantPast`（不是周期状态）。
        ///
        /// 它是事件表里「最近一条 `EventLogEntry.whoopReauthKey` 的 degraded 事件」的**缓存**，真相仍在事件表：
        /// - 写：编排器在标志翻转时先落 degraded 事件（复盘用）、再写这一行；
        /// - 失效：任何路径往事件表里加进这个 key 的 degraded 事件（`appendEvents`、`importEnvelope`）都在同一次 `save()` 里删掉
        ///   这一行——绕过编排器直接写事件的调用方（测试、将来的别处）不会让它读到过期值；
        /// - 读：`VitalsStore.whoopReauthorizationNeeded()` 先取这一行（fetchLimit 1）；没有这一行
        ///   （旧库、刚被失效）时回退一次事件扫描，并顺手把结果写成这一行（迁移式自愈）。
        public static let whoopReauthFeatureKey = "_whoopReauth"

        /// 特征键，如 "lnRMSSD"、"sleepRHR"、"steps"；或 `snapshotFeatureKey`。
        public var featureKey: String = ""
        /// 产出这一行的引擎版本（`ModelEngine.version`）。快照的版本与当前引擎不等时整段重放。
        public var engineVersion: String = ""
        /// 遗留列：后验均值 m 的 little-endian Float64 字节（`ArrayColumnCoding`）。阶段 2 不再写；read it through `mean`.
        public var meanPayload: Data = Data()
        /// 遗留列：后验协方差 C（按行优先扁平化）的 little-endian Float64 字节。阶段 2 不再写；read it through `covariance`.
        public var covariancePayload: Data = Data()
        /// 遗留列：观测方差的自由度 n。阶段 2 不再写。
        public var degreesOfFreedom: Double = 0
        /// 遗留列：观测方差的尺度 S。阶段 2 不再写。
        public var scale: Double = 0
        /// The start of the last cycle this row covers, or `Date.distantPast` for a row that is not cycle state (see the type).
        public var updatedAt: Date = Date(timeIntervalSince1970: 0)
        /// V2 新增：结构化负载（JSON）。快照行放 `EngineSnapshot`；其它行为空。
        public var payload: Data = Data()

        // MARK: - Typed accessors (not columns)

        /// 遗留列：后验均值 m，decoded from `meanPayload`.
        public var mean: [Double] {
            get { ArrayColumnCoding.doubles(from: meanPayload) }
            set { meanPayload = ArrayColumnCoding.data(fromDoubles: newValue) }
        }

        /// 遗留列：后验协方差 C，按行优先扁平化，decoded from `covariancePayload`.
        public var covariance: [Double] {
            get { ArrayColumnCoding.doubles(from: covariancePayload) }
            set { covariancePayload = ArrayColumnCoding.data(fromDoubles: newValue) }
        }

        public init(
            featureKey: String = "", engineVersion: String = "",
            mean: [Double] = [], covariance: [Double] = [],
            degreesOfFreedom: Double = 0, scale: Double = 0,
            updatedAt: Date = Date(timeIntervalSince1970: 0),
            payload: Data = Data()
        ) {
            self.featureKey = featureKey
            self.engineVersion = engineVersion
            self.meanPayload = ArrayColumnCoding.data(fromDoubles: mean)
            self.covariancePayload = ArrayColumnCoding.data(fromDoubles: covariance)
            self.degreesOfFreedom = degreesOfFreedom
            self.scale = scale
            self.updatedAt = updatedAt
            self.payload = payload
        }
    }
}
