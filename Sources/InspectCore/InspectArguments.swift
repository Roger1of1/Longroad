import Foundation
import ModelEngine

/// `dv-inspect` 的命令行参数。解析放在库里是为了能测；可执行 target 只调 `parse` 与打印。
public struct InspectArguments: Sendable, Equatable {
    /// 拷下来的 store 目录（`default.store` 所在目录，或它的上一级）。
    public var storeDirectory: String
    public var options: InspectOptions

    public init(storeDirectory: String, options: InspectOptions = InspectOptions()) {
        self.storeDirectory = storeDirectory
        self.options = options
    }

    public static let usage = """
    用法：dv-inspect <store 目录> [选项]

    把 tools/pull-device-store.sh 拷下来的库只读打开，在全部历史上跑引擎，Markdown 报告写到标准输出。
    数据只在本机处理；原始拷贝不会被改动（程序先拷一份临时副本再打开）。

    <store 目录>          default.store 所在的目录（也接受它的上一级，即含 VitalsStore/ 的目录）

    选项（默认取库里引擎快照的档案与种子；手机上还没跑过引擎时必须给 --sex 与 --age）：
      --sex male|female     覆盖性别
      --age <年>            覆盖年龄（整年）
      --trained             按「规律训练者」（ln rMSSD 先验 +0.25）
      --untrained           按非训练者
      --seed <整数>         覆盖 CUSUM 校准种子（UInt64）
      --simulations <条>    AR(1) 校准的模拟路径数（默认生产值 10000；调小只为快速试跑，报告里会标「非生产值」）
      --no-sweep            跳过精神预报的常量扫描（最耗时的一段）
      -h, --help            显示本说明

    例：swift run -c release dv-inspect /tmp/dv-store > report.md
    """

    public enum ParseError: Error, Equatable, CustomStringConvertible {
        case help
        case missingStoreDirectory
        case unknownOption(String)
        case missingValue(String)
        case invalidValue(option: String, value: String)
        case extraArgument(String)

        public var description: String {
            switch self {
            case .help: "显示用法"
            case .missingStoreDirectory: "缺 <store 目录>"
            case .unknownOption(let option): "不认识的选项 \(option)"
            case .missingValue(let option): "\(option) 后面缺值"
            case .invalidValue(let option, let value): "\(option) 的值不合法：\(value)"
            case .extraArgument(let argument): "多余的参数 \(argument)"
            }
        }
    }

    /// `arguments` 不含程序名（`CommandLine.arguments.dropFirst()`）。
    public static func parse(_ arguments: [String]) throws -> InspectArguments {
        var directory: String?
        var options = InspectOptions()
        var iterator = arguments.makeIterator()
        while let argument = iterator.next() {
            switch argument {
            case "-h", "--help":
                throw ParseError.help
            case "--sex":
                let value = try nextValue(&iterator, for: argument)
                switch value.lowercased() {
                case "male", "m", "男": options.sex = .male
                case "female", "f", "女": options.sex = .female
                default: throw ParseError.invalidValue(option: argument, value: value)
                }
            case "--age":
                let value = try nextValue(&iterator, for: argument)
                guard let age = Double(value), age.isFinite, age >= 0, age < 130 else {
                    throw ParseError.invalidValue(option: argument, value: value)
                }
                options.ageYears = age.rounded(.down)
            case "--trained":
                options.isRegularlyTrained = true
            case "--untrained":
                options.isRegularlyTrained = false
            case "--seed":
                let value = try nextValue(&iterator, for: argument)
                guard let seed = UInt64(value) else { throw ParseError.invalidValue(option: argument, value: value) }
                options.seed = seed
            case "--simulations":
                let value = try nextValue(&iterator, for: argument)
                guard let count = Int(value), count >= 1 else { throw ParseError.invalidValue(option: argument, value: value) }
                options.calibrationSimulations = count
            case "--no-sweep":
                options.includesForecastSweep = false
            default:
                if argument.hasPrefix("-") { throw ParseError.unknownOption(argument) }
                guard directory == nil else { throw ParseError.extraArgument(argument) }
                directory = argument
            }
        }
        guard let directory else { throw ParseError.missingStoreDirectory }
        return InspectArguments(storeDirectory: directory, options: options)
    }

    private static func nextValue(_ iterator: inout IndexingIterator<[String]>, for option: String) throws -> String {
        guard let value = iterator.next() else { throw ParseError.missingValue(option) }
        return value
    }
}
