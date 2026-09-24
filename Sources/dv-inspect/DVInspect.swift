import Foundation
import InspectCore

/// `dv-inspect`：Mac 端真实数据核对工具的入口。只做参数解析与打印；读库与报告全在 `InspectCore`。
///
/// 报告写标准输出（重定向到文件即可），错误与用法写标准错误。退出码：0 成功 / 显示用法，1 读库失败，2 参数错。
@main
struct DVInspect {
    static func main() async {
        #if os(macOS)
        let arguments: InspectArguments
        do {
            arguments = try InspectArguments.parse(Array(CommandLine.arguments.dropFirst()))
        } catch InspectArguments.ParseError.help {
            write(InspectArguments.usage + "\n", to: .standardOutput)
            exit(0)
        } catch {
            write("dv-inspect：\(error)\n\n\(InspectArguments.usage)\n", to: .standardError)
            exit(2)
        }
        do {
            let dataset = try await InspectStoreLoader.load(storeDirectory: URL(fileURLWithPath: arguments.storeDirectory))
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
