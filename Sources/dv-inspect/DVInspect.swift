import Foundation
import InspectCore

/// `dv-inspect`：Mac 端真实数据核对工具的入口。只做参数解析与打印；读库与报告全在 `InspectCore`。
///
/// 报告写标准输出（重定向到文件即可），错误与用法写标准错误。退出码：0 成功 / 显示用法，1 读库失败，2 参数错。
@main
struct DVInspect {
    static func main() async {
        #if os(macOS)
        var arguments: InspectArguments
        do {
            arguments = try InspectArguments.parse(Array(CommandLine.arguments.dropFirst()))
        } catch InspectArguments.ParseError.help {
            write(InspectArguments.usage + "\n", to: .standardOutput)
            exit(0)
        } catch {
            write("dv-inspect：\(error)\n\n\(InspectArguments.usage)\n", to: .standardError)
            exit(2)
        }
        // 设置页没选区域时手机的假日表跟随手机的设备地区，拷下来的文件里没有它：不给 --region 就取这台 Mac 的地区（报告头写明）。
        // 这是整个工具唯一读本机设置的地方；InspectCore 只接收结果。
        if arguments.options.deviceRegion == nil {
            arguments.options.deviceRegion = InspectOptions.DeviceRegion.of(.current, source: .thisMac)
        }
        do {
            let dataset = try await InspectStoreLoader.load(
                storeDirectory: URL(fileURLWithPath: arguments.storeDirectory),
                settingsFile: arguments.settingsPath.map { URL(fileURLWithPath: $0) }
            )
            let report = InspectReport.markdown(dataset: dataset, options: arguments.options)
            write(report, to: .standardOutput)
        } catch {
            write("dv-inspect：读库失败：\(error)\n", to: .standardError)
            exit(1)
        }
        #else
        write("dv-inspect 只在 macOS 上运行。\n", to: .standardError)
        exit(1)
        #endif
    }

    private static func write(_ text: String, to handle: FileHandle) {
        handle.write(Data(text.utf8))
    }
}
