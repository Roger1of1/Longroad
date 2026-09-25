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
    /// 手机的「设备地区」。设置页没显式选区域时，手机上的假日表跟随它（`HolidayRegion.resolve` 的第二级），
    /// 而它在手机的系统设置里、不在拷下来的文件里。nil = 按没有地区处理（解析落到 WORLD，只判星期）。
    /// `lr-inspect` 不给 `--region` 时填这台 Mac 的地区（报告头写明来源）；本类型与报告本身不读本机设置。
    public var deviceRegion: DeviceRegion?

    public init(
        sex: Sex? = nil,
        ageYears: Double? = nil,
        isRegularlyTrained: Bool? = nil,
        seed: UInt64? = nil,
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations,
        includesForecastSweep: Bool = true,
        deviceRegion: DeviceRegion? = nil
    ) {
        self.sex = sex
        self.ageYears = ageYears
        self.isRegularlyTrained = isRegularlyTrained
        self.seed = seed
        self.calibrationSimulations = calibrationSimulations
        self.includesForecastSweep = includesForecastSweep
        self.deviceRegion = deviceRegion
    }

    /// 设备地区与它从哪来。
    public struct DeviceRegion: Sendable, Equatable {
        /// ISO 3166-1 alpha-2，大写（`US`）。
        public let code: String
        public let source: Source

        public init(code: String, source: Source) {
            self.code = code.uppercased()
            self.source = source
        }

        public enum Source: Sendable, Equatable {
            /// 命令行 `--region`。
            case commandLine
            /// 这台 Mac 的地区设置（Mac 读不到手机的；多数人两台设备同一地区）。
            case thisMac
        }

        /// 给 `HolidayRegion.calendar(settings:locale:)` 的 locale：只有地区有意义（解析只看 `Locale.region`，不看语言）。
        public var locale: Locale { Locale(identifier: "und_\(code)") }

        /// 某个 locale 的地区；没有地区（`Locale.region == nil`）时 nil。
        public static func of(_ locale: Locale, source: Source) -> DeviceRegion? {
            locale.region.map { DeviceRegion(code: $0.identifier, source: source) }
        }
    }
}
