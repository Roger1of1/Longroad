import Foundation
import SwiftData

extension VitalsSchema.V1 {
    /// V1 的 `EngineStateRecord` 冻结布局（阶段 1 定稿，7 列，没有 `payload`）。
    ///
    /// **只为 `VitalsSchema.MigrationPlan` 存在。** 同一个 `@Model` 类不能同时列在
    /// V1 与 V2 的 `models` 里（`Duplicate version checksums detected`，R-15-1 实测），
    /// 所以 V1 自己嵌套一份 7 列的类，V2 嵌套一份 8 列的类，迁移计划从前者迁到后者。
    ///
    /// 嵌套在 `V1` 里、简单名仍叫 `EngineStateRecord`，而不是顶层 `EngineStateRecordV1`：
    /// SwiftData 的实体名就是类的简单名，磁盘上 V1 库的实体叫 `EngineStateRecord`，
    /// 快照类型必须同名才对得上；叫 `EngineStateRecordV1` 会被当成「删一个实体、
    /// 加一个实体」，旧行全部丢失。（Apple WWDC23「Model your schema with SwiftData」
    /// 的 `SampleTripsSchemaV1.Trip` 就是这个模式。）
    /// `SchemaMigrationTests.nestedClassesShareEntityName` 钉住了实体名。
    ///
    /// 类型本身按 R-15-1 字面裁定为 `public`（生产代码除 `V1.models` 外不应引用它，
    /// 但访问级别不再作为这层保护——测试与 `V1.models` 都不需要它是 public，public
    /// 只是遵从裁定字面）。成员与 `init` 保持 internal，不放大冻结布局的可见面。
    /// **不要改这个类**——它是历史布局的快照，改了就不再对应真实的 V1 库；
    /// `SchemaMigrationTests.onlyEngineStateGainsPayload` 把这 7 列逐字钉住了。
    @Model
    public final class EngineStateRecord {
        var featureKey: String = ""
        var engineVersion: String = ""
        var mean: [Double] = []
        var covariance: [Double] = []
        var degreesOfFreedom: Double = 0
        var scale: Double = 0
        var updatedAt: Date = Date(timeIntervalSince1970: 0)

        init(
            featureKey: String = "", engineVersion: String = "",
            mean: [Double] = [], covariance: [Double] = [],
            degreesOfFreedom: Double = 0, scale: Double = 0,
            updatedAt: Date = Date(timeIntervalSince1970: 0)
        ) {
            self.featureKey = featureKey
            self.engineVersion = engineVersion
            self.mean = mean
            self.covariance = covariance
            self.degreesOfFreedom = degreesOfFreedom
            self.scale = scale
            self.updatedAt = updatedAt
        }
    }
}
