import Foundation
import SwiftData

extension VitalsSchema.V2 {
    /// `DailySettlement` 的冻结布局（阶段 1/2 定稿，15 列，V1 与 V2 共用）。
    ///
    /// **只为 `VitalsSchema.MigrationPlan` 存在。** 阶段 3 Task 10 给 `DailySettlement` 加了
    /// 13 列年龄与微生命字段，同一个 `@Model` 类的布局一旦跨版本变化就不能同时列在
    /// V2 与 V3 的 `models` 里（`Duplicate version checksums detected`，R-15-1 实测，同款
    /// 处理见 `EngineStateRecordV1` 的类型文档），所以 V2 自己嵌套一份 15 列的冻结类，
    /// V3 嵌套一份 28 列的类（`Sources/Storage/DailySettlement.swift`），迁移计划从前者
    /// 迁到后者。V1 与 V2 的 `DailySettlement` 布局从未变过，直接共用这一个冻结类
    /// （`VitalsSchema.V1.models` 也引用它）。
    ///
    /// 嵌套在 `V2` 里、简单名仍叫 `DailySettlement`：SwiftData 的实体名是类的简单名，
    /// 磁盘上 V1/V2 库的实体叫 "DailySettlement"，冻结类必须同名才对得上；叫别的名字
    /// 会被当成「删一个实体、加一个实体」，旧行全部丢失。
    ///
    /// 类型本身按 R-15-1 裁定为 `public`（`V1.models`/`V2.models` 之外不应引用），成员与
    /// `init` 保持 internal，不放大冻结布局的可见面。**不要改这个类**——它是 V1/V2
    /// 历史布局的快照，改了就不再对应真实的 V1/V2 库；`SchemaMigrationV3Tests` 的
    /// 迁移测试用它逐字段核对旧行。
    @Model
    public final class DailySettlement {
        var cycleID: String = ""
        var sleepID: String = ""
        var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
        var settledAt: Date = Date(timeIntervalSince1970: 0)
        var microlives: Double = 0
        var microlivesLower: Double = 0
        var microlivesUpper: Double = 0
        var baselineAgeLower: Double = 0
        var baselineAgeUpper: Double = 0
        var statusTier: Int = 0
        var contextLabels: [String] = []
        var headline: String = ""
        var advice: String = ""
        var dataQuality: String = DataQuality.complete.rawValue
        var isProvisional: Bool = false

        init(
            cycleID: String = "", sleepID: String = "",
            sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0),
            settledAt: Date = Date(timeIntervalSince1970: 0),
            microlives: Double = 0, microlivesLower: Double = 0, microlivesUpper: Double = 0,
            baselineAgeLower: Double = 0, baselineAgeUpper: Double = 0,
            statusTier: Int = 0, contextLabels: [String] = [],
            headline: String = "", advice: String = "",
            dataQuality: String = DataQuality.complete.rawValue,
            isProvisional: Bool = false
        ) {
            self.cycleID = cycleID
            self.sleepID = sleepID
            self.sourceUpdatedAt = sourceUpdatedAt
            self.settledAt = settledAt
            self.microlives = microlives
            self.microlivesLower = microlivesLower
            self.microlivesUpper = microlivesUpper
            self.baselineAgeLower = baselineAgeLower
            self.baselineAgeUpper = baselineAgeUpper
            self.statusTier = statusTier
            self.contextLabels = contextLabels
            self.headline = headline
            self.advice = advice
            self.dataQuality = dataQuality
            self.isProvisional = isProvisional
        }
    }
}
