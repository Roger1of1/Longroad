import EngineReplayLab
import Foundation

// 规格 13 的误报率回放（完整版）。用法：
//   swift run -c release EngineReplayCLI [--preset full|smoke] [--users N] [--null-only] [--output docs/replay-results.md]
// 不给 --output 时把生成段打到标准输出；给了就嵌进该文件第 15 节「长期层 ln rMSSD 的调参（裁定 R-F3）」的两个标记之间
// （没有标记则追加），标记外的人写分析与第 8–14 节（2.1.0、2.2.0、2.3.0、2.7.0、2.8.0、2.10.0、2.11.0 的冻结结果）不动。
// --null-only 只跑空跑（冻结上限的各 L 也只跑空跑；ln rMSSD 网格只剩生产口径的空跑，检出列为空）：数值体检用
// （O 表与 L 表最后一列的空跑人数、P 表），约为完整版的五分之一时间。
// 命令行工具的标准输出与标准错误用 FileHandle（全局约束：库里不许 print）。

func writeLine(_ text: String, to handle: FileHandle = .standardError) {
    handle.write(Data((text + "\n").utf8))
}

func value(after flag: String, in arguments: [String]) -> String? {
    guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}

let arguments = CommandLine.arguments
var configuration: ReplayConfiguration
switch value(after: "--preset", in: arguments) ?? "full" {
case "full":
    configuration = .full
case "smoke":
    configuration = .smoke
case let other:
    writeLine("未知 preset：\(other)（可选 full、smoke）")
    exit(2)
}
if let users = value(after: "--users", in: arguments).flatMap(Int.init), users > 0 {
    configuration.usersPerSeed = users
}
if arguments.contains("--null-only") {
    configuration.scenarios = [.null]
}
let command = (["swift run -c release EngineReplayCLI"] + arguments.dropFirst()).joined(separator: " ")

let total = configuration.populationSeeds.count * configuration.usersPerSeed
writeLine("回放 \(total) 人 × \(configuration.scenarios.count) 个场景，校准 \(configuration.calibrationSimulations) 条……")
let clock = ContinuousClock()
let start = clock.now
let results = await ReplayLab.run(configuration) { done, all in
    if done % 10 == 0 || done == all {
        writeLine("  \(done)/\(all)")
    }
}
writeLine("完成，用时 \(clock.now - start)")

let generated = ReplayReport.markdown(results, command: command)
guard let output = value(after: "--output", in: arguments) else {
    writeLine(generated, to: .standardOutput)
    exit(0)
}
let url = URL(fileURLWithPath: output)
do {
    let existing = FileManager.default.fileExists(atPath: url.path) ? try String(contentsOf: url, encoding: .utf8) : ""
    try ReplayReport.embed(generated, into: existing).write(to: url, atomically: true, encoding: .utf8)
    writeLine("已写入 \(output)")
} catch {
    writeLine("写入 \(output) 失败：\(error)")
    exit(1)
}
