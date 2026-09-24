import Foundation
import ModelEngine

/// 报告的可调项。默认值 = 生产口径：档案与种子取库里引擎快照的，校准预算取生产值。
public struct InspectOptions: Sendable, Equatable {
    /// 覆盖快照里的性别；nil = 用快照的。
    public var sex: Sex?
    /// 覆盖快照里的年龄（整年）；nil = 用快照的。
    public var ageYears: Double?
    /// 覆盖快照里的「规律训练者」；nil = 用快照的（没有快照时按否）。
    public var isRegularlyTrained: Bool?
    /// 覆盖快照里的种子；nil = 用快照的（没有快照时 0，报告里注明）。
    public var seed: UInt64?
    /// AR(1) 校准的模拟路径条数。默认生产值 `EngineParameters.CUSUM.calibrationSimulations`；测试用小预算。
    public var calibrationSimulations: Int
    /// 精神预报的参数扫描要不要做（最耗时的一段；测试可关）。
    public var includesForecastSweep: Bool

    public init(
        sex: Sex? = nil,
        ageYears: Double? = nil,
        isRegularlyTrained: Bool? = nil,
        seed: UInt64? = nil,
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations,
        includesForecastSweep: Bool = true
    ) {
        self.sex = sex
        self.ageYears = ageYears
        self.isRegularlyTrained = isRegularlyTrained
        self.seed = seed
        self.calibrationSimulations = calibrationSimulations
        self.includesForecastSweep = includesForecastSweep
    }
}
