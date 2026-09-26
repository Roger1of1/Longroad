import EngineReplayLab
import Foundation

// 规格 13 的误报率回放（完整版）。用法：
//   swift run -c release EngineReplayCLI [--preset full|holdout|rf3|smoke|apple|apple-holdout|apple-ablation|apple-gate|apple-gate-holdout] [--users N] [--null-only] [--cross-source] [--sri-only]
//                                        [--output docs/replay-results.md]
// 预设（阶段 7 Task 1 起）：full = 阶段 7 人群、调参种子 20260923–25（写最新一节的调参子表：Task 16 起第 22 节，第 16、19 节冻结）；
// holdout = 同构成、留出种子 20260926–28（写最新一节的留出子表）；rf3 = 第 15 节那次（阶段 6 人群 + R-F3 网格）的逐位复现（写第 15 节）；smoke = 缩小版。
// 不给 --output 时把生成段打到标准输出；给了就嵌进该文件对应节的两个标记之间（没有标记则追加），标记外的人写分析与别的节不动。
// --null-only 只跑空跑（冻结上限的各 L 也只跑空跑；配了 ln rMSSD 网格时只剩生产口径的空跑，检出列为空）：数值体检用
// （O 表与 L 表最后一列的空跑人数、P 表），约为完整版的五分之一时间。`--preset rf3 --null-only` 与阶段 7 之前的
// `--preset full --null-only` 逐字节相同（除命令行一行），用来核对实验室改动没有动引擎。
// --cross-source（阶段 7 Task 5）只跑空跑、急性注入与 WHOOP 阶跃（不跑冻结上限的重跑），只写运行信息与 X 表的跨源行，
// 嵌进第 17 节（`full` → 调参子表 17.，`holdout` → 留出子表 17h.）；第 16 节不动。
// --sri-only（阶段 7 Task 6）只跑 SRI 通道（不跑引擎）：两个变体（现行 V₀ 与覆盖感知 3.4.0）的 U 表、作息不规律响应、身体年龄 SRI 项的
// 新旧之差与预注册判定，嵌进第 18 节（`full` → 18.，`holdout` → 18h.）；第 16 节不动。约 3 秒。
// apple / apple-holdout（阶段 7 车道 I Task 29）：只戴 Apple Watch 的成对队列（WHOOP 与 Apple 口径的空跑与急性注入）。T33a（ModelEngine 2.14.0）
// 起写第 24 节的 AG–AJ 表（`apple` → 24.，`apple-holdout` → 24h.）；第 23 节（2.13.0 的「现行」）冻结。
// apple-ablation（车道 I T33c，诊断）：WHOOP 与 Apple 口径各消融的空跑与急性注入，写第 25 节的 AK 表（引擎未改）。
// apple-gate / apple-gate-holdout（车道 I T33d，预注册见车道 I 计划 T33d）：与 apple / apple-holdout 同一批人与场景，写第 26 节的
// AL（Apple 档案呼吸率门的网格：检出、提醒精度、检出延迟）与 AM（按性别预算与判定）表（`apple-gate` → 26.，`apple-gate-holdout` → 26h.）。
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
let section: ReplayReport.Section
let preset = value(after: "--preset", in: arguments) ?? "full"
switch preset {
case "full":
    configuration = .full
    section = .p7Hysteresis
case "holdout":
    configuration = .holdout
    section = .p7HysteresisHoldout
case "rf3":
    configuration = .rf3
    section = .hrvTuning
case "smoke":
    configuration = .smoke
    section = .p7Hysteresis
case "apple":
    configuration = .apple
    section = .p7AppleDevice
case "apple-holdout":
    configuration = .appleHoldout
    section = .p7AppleDeviceHoldout
case "apple-ablation":
    configuration = .appleAblation
    section = .p7AppleAblation
case "apple-gate":
    configuration = .apple
    section = .p7AppleGate
case "apple-gate-holdout":
    configuration = .appleHoldout
    section = .p7AppleGateHoldout
case let other:
    writeLine("未知 preset：\(other)（可选 full、holdout、rf3、smoke、apple、apple-holdout、apple-ablation、apple-gate、apple-gate-holdout）")
    exit(2)
}
if let users = value(after: "--users", in: arguments).flatMap(Int.init), users > 0 {
    configuration.usersPerSeed = users
}
if arguments.contains("--null-only") {
    configuration.scenarios = [.null]
}
let crossSourceOnly = arguments.contains("--cross-source")
let sriOnly = arguments.contains("--sri-only")
if crossSourceOnly && sriOnly {
    writeLine("--cross-source 与 --sri-only 二选一")
    exit(2)
}
if crossSourceOnly || sriOnly {
    guard preset == "full" || preset == "holdout" || preset == "smoke" else {
        writeLine("\(crossSourceOnly ? "--cross-source" : "--sri-only") 只配 full、holdout 或 smoke")
        exit(2)
    }
}
if crossSourceOnly {
    configuration.scenarios = [.null, .acute, .whoopStep]
    configuration.levelFreezeCaps = []
}
let outputSection: ReplayReport.Section
if crossSourceOnly {
    outputSection = preset == "holdout" ? .p7CrossSourceHoldout : .p7CrossSource
} else if sriOnly {
    outputSection = preset == "holdout" ? .p7SRIHoldout : .p7SRI
} else {
    outputSection = section
}
let command = (["swift run -c release EngineReplayCLI"] + arguments.dropFirst()).joined(separator: " ")

let total = configuration.populationSeeds.count * configuration.usersPerSeed
let clock = ContinuousClock()
let start = clock.now
let generated: String
if sriOnly {
    writeLine("SRI 通道 \(total) 人（不跑引擎）……")
    let tally = await ReplayLab.runSRI(configuration) { done, all in
        if done % 30 == 0 || done == all {
            writeLine("  \(done)/\(all)")
        }
    }
    writeLine("完成，用时 \(clock.now - start)")
    generated = ReplayReport.sriMarkdown(tally, configuration: configuration, command: command, section: outputSection)
} else {
    writeLine("回放 \(total) 人 × \(configuration.scenarios.count) 个场景，校准 \(configuration.calibrationSimulations) 条……")
    let results = await ReplayLab.run(configuration) { done, all in
        if done % 10 == 0 || done == all {
            writeLine("  \(done)/\(all)")
        }
    }
    writeLine("完成，用时 \(clock.now - start)")
    if crossSourceOnly {
        generated = ReplayReport.crossSourceMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple" || preset == "apple-holdout" {
        generated = ReplayReport.appleMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-ablation" {
        generated = ReplayReport.appleAblationMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-gate" || preset == "apple-gate-holdout" {
        generated = ReplayReport.appleGateMarkdown(results, command: command, section: outputSection)
    } else {
        generated = ReplayReport.markdown(results, command: command, section: outputSection)
    }
}
guard let output = value(after: "--output", in: arguments) else {
    writeLine(generated, to: .standardOutput)
    exit(0)
}
let url = URL(fileURLWithPath: output)
do {
    let existing = FileManager.default.fileExists(atPath: url.path) ? try String(contentsOf: url, encoding: .utf8) : ""
    try ReplayReport.embed(generated, into: existing, section: outputSection).write(to: url, atomically: true, encoding: .utf8)
    writeLine("已写入 \(output)")
} catch {
    writeLine("写入 \(output) 失败：\(error)")
    exit(1)
}
