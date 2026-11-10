import EngineReplayLab
import Foundation

// 规格 13 的误报率回放（完整版）。用法：
//   swift run -c release EngineReplayCLI [--preset full|holdout|rf3|smoke|apple|apple-holdout|apple-ablation|apple-gate|apple-gate-holdout|apple-t37|apple-t37-holdout|apple-t37b|apple-t37b-holdout|apple-load|apple-load-holdout|apple-slope|apple-slope-holdout] [--users N] [--null-only] [--cross-source] [--sri-only]
//                                        [--associations] [--off-signal]
//                                        [--output docs/replay-results.md]
// 预设（阶段 7 Task 1 起）：full = 阶段 7 人群、调参种子 20260923–25，写第 20.5 节（T11 采纳 A3 之后；第 16、19、22 节冻结）；
// holdout = 同构成、留出种子 20260926–28，写 20.5h.；rf3 = 第 15 节那次的构成（阶段 6 人群 + R-F3 网格，写第 15 节的标记；引擎是现行的，
// 第 15 节是 2.11.0 的数字）；smoke = 缩小版（写第 22 节的标记，只作试跑）。
// 不给 --output 时把生成段打到标准输出；给了就嵌进该文件对应节的两个标记之间（没有标记则追加），标记外的人写分析与别的节不动。
// --null-only 只跑空跑（冻结上限的各 L 也只跑空跑；配了 ln rMSSD 网格时只剩生产口径的空跑，检出列为空）：数值体检用
// （O 表与 L 表最后一列的空跑人数、P 表），约为完整版的五分之一时间。改实验室前后各跑一次 `--preset rf3 --null-only`，
// 两份逐字节相同（除命令行一行）即实验室改动没有动阶段 6 路径与引擎。
// --cross-source（阶段 7 Task 5）只跑空跑、急性注入与 WHOOP 阶跃（不跑冻结上限的重跑），只写运行信息与 X 表的跨源行，
// 嵌进第 17 节（`full` → 调参子表 17.，`holdout` → 留出子表 17h.）；第 16 节不动。
// --sri-only（阶段 7 Task 6）只跑 SRI 通道（不跑引擎）：两个变体（现行 V₀ 与覆盖感知 3.4.0）的 U 表、作息不规律响应、身体年龄 SRI 项的
// 新旧之差与预注册判定，嵌进第 18 节（`full` → 18.，`holdout` → 18h.）；第 16 节不动。约 3 秒。
// --acute-grid（阶段 7 Task 10）：A3 的预注册网格（AE 表，第 20 节）——在调参种子（full）上逐阶段选，再把全部格在留出种子（holdout）上
// 原样重跑；只跑空跑与急性注入，--preset 只决定规模（full = 完整版、smoke = 缩小版的两组种子）。
// --acute-round4（T11 第四轮，裁定 R-P7-C12）：3-03 / 3-06 / 3-08 × 阈值倍数 6 档，调参种子上选、留出与新种子（20261001–03）上判，
// V₀ 同批成对；写第 20.4 节（标记 replay-results-p7-11-round4）。--preset smoke 为缩小版（种子各 +3、+6）。
// apple / apple-holdout（阶段 7 车道 I Task 29）：只戴 Apple Watch 的成对队列（WHOOP 与 Apple 口径的空跑与急性注入）。T33a（ModelEngine 2.14.0）
// 起写第 24 节的 AG–AJ 表（`apple` → 24.，`apple-holdout` → 24h.）；第 23 节（2.13.0 的「现行」）冻结。
// apple-ablation（车道 I T33c，诊断）：WHOOP 与 Apple 口径各消融的空跑与急性注入，写第 25 节的 AK 表（引擎未改）。
// apple-gate / apple-gate-holdout（车道 I T33d，预注册见车道 I 计划 T33d）：与 apple / apple-holdout 同一批人与场景，写第 26 节的
// AL（Apple 档案呼吸率门的网格：检出、提醒精度、检出延迟）与 AM（按性别预算与判定）表（`apple-gate` → 26.，`apple-gate-holdout` → 26h.）。
// apple-t37 / apple-t37-holdout（车道 I T37 的第一部分）：同一批人与场景，在当前引擎（T11 采纳之后）上写第 27 节 AG–AJ 与 AL（→ 27.、27h.）。
// apple-t37b / apple-t37b-holdout（车道 I T37 第二部分，裁定 R-P7-I23）：WHOOP 与 Apple 各一份空跑、急性注入、ln rMSSD −0.12，在当前生产引擎上写
// 第 35 节 AG 与 AT–AW：(a) 按性别硬预算、(b) T16 生产 (m, n) 对 Apple 的 (0, 1)、(c) T21 生产设置（→ 35.、35h.）。
// --final（阶段 7 Task 28 收口，执行口径 R-P7-H12）：配 full / holdout 写第 37 节（全表前加 37.Ω 硬预算逐条勾），配 apple / apple-holdout
// 写 37a. / 37ah.（第 27 节同一套 AG–AJ、AL）。
// apple-load / apple-load-holdout（车道 I T33b，裁定 R-P7-I24）：WHOOP 与 Apple 白天负荷的 L∅ / L0 / L1 各一份空跑与急性注入，写第 36 节
// AJ2 / AJ3（→ 36.、36h.）。
// apple-slope / apple-slope-holdout（车道 I T38，预注册见车道 I 计划 T38 节）：同一批人，WHOOP 与 Apple 口径各一份空跑与三个 HRV 慢变化注入，
// 写第 29 节的 AN（只有 SDNN 的表的坡度变体）与 AN2（判定）表（→ 29.、29h.）。
// --menstrual-grid（阶段 7 Task 12）：V 表的预注册网格（第 21 节 21.G.）——现行对照 V0、四个候选 M1–M4（新相位 × 四种黄体期处理，
// 生殖区间没读到）与 Q2 假设 Q1–Q4（只报告），调参种子上选、留出种子上原样重跑；只跑空跑与急性注入。--preset 只决定规模
//（full = 调参 + 留出两组完整版、smoke = 缩小版的两组种子）；--no-what-if 不跑 Q1–Q4。
// --labels（阶段 7 Task 15，执行口径见计划 T15、裁定 R-P7-H8）：W2 表——现行、T15₀ 与 ALTITUDE 八格，空跑 + 急性注入 + 高原行，
// 写第 31 节（`--preset full` → 31.，`--preset holdout` → 31h.；留出时用 `--selected A<n>` 传调参种子选中的格）。
// --menstrual-grid-2（阶段 7 Task 12 第二次预注册，裁定 R-P7-M13）：V0 + Q1–Q4（读得到健康 app 记录）× 两档记录比例（0.5、1.0），
// 选择种子 20261004–06 上选、确认种子 20261007–09 上确认，写第 21 节 21.Q.；只跑空跑与急性注入。--preset full / smoke 同上。
// --associations（阶段 7 Task 25）只跑空跑（不跑冻结上限的重跑），只写运行信息与 AA 表（真值 + 检验：掷币报出率、饮酒检出与偏差），
// 嵌进第 28 节（`full` → 28.，`holdout` → 28h.）。
// --daytime-gate（阶段 7 Task 13，执行口径见计划 T13、裁定 R-P7-H10）：X2 / X3 表——生产与「门 + 白天零步心率」变体各让引擎整段重跑空跑与急性注入，
// 写第 33 节（`--preset full` → 33.，`--preset holdout` → 33h.）。
// --cardio（阶段 7 Task 18，执行口径见计划 T18、裁定 R-P7-H11）：AD 表的引擎部分——生产引擎上的空跑与 VO2 大幅度下降，两通道的空跑发现、
// 长期层合计与推送，判哪个通道进周报；写第 34 节（`--preset full` → 34.，`--preset holdout` → 34h.）。
// --long-term-inference（阶段 7 Task 17，执行口径见计划 T17、裁定 R-P7-H9）：AC 表——C0 现行、C1 HAC、C2 AR(1) GLS 各让引擎整段重跑空跑、
// 只有噪声与五个慢变化注入，写第 32 节（`--preset full` → 32.，`--preset holdout` → 32h.；留出时用 `--selected C1|C2` 传调参种子选中的候选）。
// --off-signal-2（阶段 7 Task 21 第二次口径，裁定 R-P7-E46）同上只跑空跑与急性注入，写 Y3 / Y4（第 30b 节：full → 30b.、holdout → 30bh.、
// fresh → 30bf.，新种子 20261001–03）。
// --off-signal（阶段 7 Task 21，执行口径见计划 T21、裁定 R-P7-E45）只跑空跑与急性注入，写「有点不对劲」的 Y 表（生产设置与预注册六格）与判定，
// 嵌进第 30 节（`full` → 30.，`holdout` → 30h.）。
// --comparators (AC-1, preregistration docs/plans/2026-11-02-ac1-external-comparators-preregistration.md): Longroad's acute rule beside
// the NightSignal-style and CuSum comparator arms on the null and acute runs, WHOOP-format and Apple Watch panels, tuning seeds
// (select) and holdout seeds (confirm) in one run; writes section 38 (marker replay-results-ac1). --preset full (default) or smoke;
// --whoop-only skips the Apple Watch panel.
// --acute-gap (the Apple acute-gap diagnosis, 2 November 2026; lab only): where Longroad's acute rule loses the infection clusters
// AC-1's matched NightSignal-style cell detects, on the null and acute runs of both panels; writes section 39 (marker
// replay-results-apple-acute-gap). --preset full (default, tuning seeds), holdout or smoke; --whoop-only skips the Apple Watch panel.
// --realism (TS-6 realism variants, preregistration docs/plans/2026-11-02-replay-realism-generator-preregistration.md, section 7):
// the variants that passed the realism gate beside production, on the population, users, nights and calibration budget of
// --preset full (default), holdout, apple or apple-holdout; writes section 40 (markers replay-results-realism, -holdout, -apple,
// -apple-holdout). It refuses to run before the gate's record is committed (`RealismGateRecord.current`, check S7).
// --level-shift (RD-2's changepoint shadow, 2 November 2026; lab only): the shadow detector beside production on unlabelled steps
// injected into the readings of the null runs, Apple Watch panel first; writes section 41 (marker replay-results-rd2). --preset full
// (default, tuning seeds), holdout or smoke; --whoop-only skips the Apple Watch panel.
// --apple-acute-gap (preregistration docs/plans/2026-11-02-apple-acute-gap-preregistration.md, approved 3 November 2026; Stage A,
// lab only): the Apple acute-gap grid. --preset full (default, tuning seeds: every cell, the combination step, the selection, the
// robustness rows; section 42, marker replay-results-apple-acute-gap-grid), holdout (42h., -holdout) and apple-gap-fresh (42f., -fresh,
// seeds 20261102–04) confirm the cell the tuning seeds selected, read from the --output file's tuning section or given with
// --selected <cell id> (no reselection); smoke is a small check of the tuning run.
// --daily-age (the figure's daily age, 10 November 2026; a design lane's preview, lab only; design note
// docs/plans/2026-11-10-figure-daily-age-design.md): the proposed daily level and four variants over the null and acute runs of the
// Apple Watch and WHOOP-format panels, and the null runs of TS-6 V1a and V7; writes section 43 (marker replay-results-daily-age).
// --preset full (default, tuning seeds), holdout or smoke; --apple-only skips the WHOOP-format panels; --no-realism skips V1a and V7.
// --picture-combinations (preregistration docs/plans/2026-11-10-picture-combinations-preregistration.md, a DRAFT: do not run before
// Roger approves it): the downhill's candidates, the daily age's reference window and the strain day, with the common yardstick,
// on the daily age's panels; writes section 44 (marker replay-results-picture-combinations) with --preset full (default, tuning
// seeds: selects), or 44h. (-holdout) with --preset holdout --selected <A>,<B>,<C> (confirms, no reselection); smoke is a small
// check; --apple-only and --no-realism as for --daily-age. Refuses to run without --approved (given only after the approval).
// 命令行工具的标准输出与标准错误用 FileHandle（全局约束：库里不许 print）。

func writeLine(_ text: String, to handle: FileHandle = .standardError) {
    handle.write(Data((text + "\n").utf8))
}

func value(after flag: String, in arguments: [String]) -> String? {
    guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
    return arguments[index + 1]
}

/// 写进报告的命令行一行。
func commandLine(_ arguments: [String]) -> String {
    (["swift run -c release EngineReplayCLI"] + arguments.dropFirst()).joined(separator: " ")
}

/// `--users N`（N > 0）覆盖每组种子的人数。
func applyUsers(_ configuration: inout ReplayConfiguration, _ arguments: [String]) {
    if let users = value(after: "--users", in: arguments).flatMap(Int.init), users > 0 {
        configuration.usersPerSeed = users
    }
}

/// 不给 `--output` 时把生成段打到标准输出；给了就嵌进该文件 `section` 的两个标记之间（没有标记则追加），写入失败退出码 1。
func emit(_ generated: String, section: ReplayReport.Section, arguments: [String]) {
    guard let output = value(after: "--output", in: arguments) else {
        writeLine(generated, to: .standardOutput)
        return
    }
    let url = URL(fileURLWithPath: output)
    do {
        let existing = FileManager.default.fileExists(atPath: url.path) ? try String(contentsOf: url, encoding: .utf8) : ""
        try ReplayReport.embed(generated, into: existing, section: section).write(to: url, atomically: true, encoding: .utf8)
        writeLine("已写入 \(output)")
    } catch {
        writeLine("写入 \(output) 失败：\(error)")
        exit(1)
    }
}

let arguments = CommandLine.arguments
if arguments.contains("--acute-grid") {
    await runAcuteGrid(arguments: arguments)
    exit(0)
}
if arguments.contains("--acute-round4") {
    await runAcuteRound4(arguments: arguments)
    exit(0)
}
if arguments.contains("--menstrual-grid") {
    await runMenstrualGrid(arguments: arguments)
    exit(0)
}
if arguments.contains("--menstrual-grid-2") {
    await runMenstrualRecordsGrid(arguments: arguments)
    exit(0)
}
if arguments.contains("--labels") {
    await runLabels(arguments: arguments)
    exit(0)
}
if arguments.contains("--long-term-inference") {
    await runLongTermInference(arguments: arguments)
    exit(0)
}
if arguments.contains("--daytime-gate") {
    await runDaytimeGate(arguments: arguments)
    exit(0)
}
if arguments.contains("--cardio") {
    await runCardio(arguments: arguments)
    exit(0)
}
if arguments.contains("--comparators") {
    await runComparators(arguments: arguments)
    exit(0)
}
if arguments.contains("--acute-gap") {
    await runAcuteGap(arguments: arguments)
    exit(0)
}
if arguments.contains("--realism") {
    await runRealism(arguments: arguments)
    exit(0)
}
if arguments.contains("--level-shift") {
    await runLevelShift(arguments: arguments)
    exit(0)
}
if arguments.contains("--apple-acute-gap") {
    await runAppleAcuteGap(arguments: arguments)
    exit(0)
}
if arguments.contains("--daily-age") {
    await runDailyAge(arguments: arguments)
    exit(0)
}
if arguments.contains("--picture-combinations") {
    await runPictureCombinations(arguments: arguments)
    exit(0)
}
var configuration: ReplayConfiguration
let section: ReplayReport.Section
let preset = value(after: "--preset", in: arguments) ?? "full"
switch preset {
case "full":
    configuration = .full
    section = .p7A3          // 第 20.5 节（T11；Mac 分支上生成时标 2.14.0，合入后为 ModelEngine 2.15.0）；第 16、22 节冻结
case "holdout":
    configuration = .holdout
    section = .p7A3Holdout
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
case "apple-t37":
    configuration = .apple
    section = .p7AppleT37
case "apple-t37-holdout":
    configuration = .appleHoldout
    section = .p7AppleT37Holdout
case "apple-t37b":
    configuration = .appleT37b
    section = .p7AppleT37b
case "apple-t37b-holdout":
    configuration = .appleT37bHoldout
    section = .p7AppleT37bHoldout
case "apple-load":
    configuration = .appleLoad
    section = .p7AppleLoad
case "apple-load-holdout":
    configuration = .appleLoadHoldout
    section = .p7AppleLoadHoldout
case "apple-slope":
    configuration = .appleSlope
    section = .p7AppleSlope
case "apple-slope-holdout":
    configuration = .appleSlopeHoldout
    section = .p7AppleSlopeHoldout
case "fresh" where arguments.contains("--off-signal-2"):
    // T21 第二次口径的新种子确认组（裁定 R-P7-E46）：只配 --off-signal-2。
    configuration = .fresh
    section = .p7OffSignal2Fresh
case let other:
    writeLine("未知 preset：\(other)（可选 full、holdout、rf3、smoke、apple、apple-holdout、apple-ablation、apple-gate、apple-gate-holdout、apple-t37、apple-t37-holdout、apple-t37b、apple-t37b-holdout、apple-load、apple-load-holdout、apple-slope、apple-slope-holdout）")
    exit(2)
}
applyUsers(&configuration, arguments)
if arguments.contains("--null-only") {
    configuration.scenarios = [.null]
}
let crossSourceOnly = arguments.contains("--cross-source")
let sriOnly = arguments.contains("--sri-only")
let associationsOnly = arguments.contains("--associations")
let offSignalOnly = arguments.contains("--off-signal")
let offSignal2Only = arguments.contains("--off-signal-2")
if [crossSourceOnly, sriOnly, associationsOnly, offSignalOnly, offSignal2Only].filter({ $0 }).count > 1 {
    writeLine("--cross-source、--sri-only、--associations、--off-signal 与 --off-signal-2 五选一")
    exit(2)
}
if crossSourceOnly || sriOnly || associationsOnly || offSignalOnly {
    guard preset == "full" || preset == "holdout" || preset == "smoke" else {
        let flag = crossSourceOnly ? "--cross-source" : sriOnly ? "--sri-only" : associationsOnly ? "--associations" : "--off-signal"
        writeLine("\(flag) 只配 full、holdout 或 smoke")
        exit(2)
    }
}
if offSignal2Only {
    guard preset == "full" || preset == "holdout" || preset == "fresh" || preset == "smoke" else {
        writeLine("--off-signal-2 只配 full、holdout、fresh 或 smoke")
        exit(2)
    }
}
if crossSourceOnly {
    configuration.scenarios = [.null, .acute, .whoopStep]
    configuration.levelFreezeCaps = []
}
if associationsOnly {
    configuration.scenarios = [.null]
    configuration.levelFreezeCaps = []
}
if offSignalOnly || offSignal2Only {
    configuration.scenarios = [.null, .acute]
    configuration.levelFreezeCaps = []
}
// 阶段 7 Task 28 收口（执行口径 R-P7-H12）：`--final` 只配 full / holdout / apple / apple-holdout，写第 37 节。
let finalRun = arguments.contains("--final")
if finalRun {
    guard ["full", "holdout", "apple", "apple-holdout"].contains(preset),
          ![crossSourceOnly, sriOnly, associationsOnly, offSignalOnly, offSignal2Only].contains(true) else {
        writeLine("--final 只配 full、holdout、apple、apple-holdout，且不与 --cross-source / --sri-only / --associations / --off-signal / --off-signal-2 同用")
        exit(2)
    }
}
let outputSection: ReplayReport.Section
if finalRun {
    switch preset {
    case "holdout": outputSection = .p7FinalHoldout
    case "apple": outputSection = .p7FinalApple
    case "apple-holdout": outputSection = .p7FinalAppleHoldout
    default: outputSection = .p7Final
    }
} else if crossSourceOnly {
    outputSection = preset == "holdout" ? .p7CrossSourceHoldout : .p7CrossSource
} else if associationsOnly {
    outputSection = preset == "holdout" ? .p7AssociationsHoldout : .p7Associations
} else if offSignalOnly {
    outputSection = preset == "holdout" ? .p7OffSignalHoldout : .p7OffSignal
} else if offSignal2Only {
    outputSection = preset == "holdout" ? .p7OffSignal2Holdout : preset == "fresh" ? .p7OffSignal2Fresh : .p7OffSignal2
} else if sriOnly {
    outputSection = preset == "holdout" ? .p7SRIHoldout : .p7SRI
} else {
    outputSection = section
}
let command = commandLine(arguments)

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
    } else if preset == "apple" || preset == "apple-holdout" || preset == "apple-t37" || preset == "apple-t37-holdout" {
        generated = ReplayReport.appleMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-load" || preset == "apple-load-holdout" {
        generated = ReplayReport.appleLoadMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-t37b" || preset == "apple-t37b-holdout" {
        generated = ReplayReport.appleT37bMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-ablation" {
        generated = ReplayReport.appleAblationMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-gate" || preset == "apple-gate-holdout" {
        generated = ReplayReport.appleGateMarkdown(results, command: command, section: outputSection)
    } else if preset == "apple-slope" || preset == "apple-slope-holdout" {
        generated = ReplayReport.appleSlopeMarkdown(results, command: command, section: outputSection)
    } else if associationsOnly {
        generated = ReplayReport.associationsMarkdown(results, command: command, section: outputSection)
    } else if offSignalOnly {
        generated = ReplayReport.offSignalMarkdown(results, command: command, section: outputSection)
    } else if offSignal2Only {
        generated = ReplayReport.offSignalSecondMarkdown(results, command: command, section: outputSection)
    } else if finalRun {
        generated = ReplayReport.finalMarkdown(results, command: command, section: outputSection)
    } else {
        generated = ReplayReport.markdown(results, command: command, section: outputSection)
    }
}
emit(generated, section: outputSection, arguments: arguments)

/// `--acute-grid`：AE 表（阶段 7 Task 10）。
func runAcuteGrid(arguments: [String]) async {
    var tuning: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full", "holdout":
        tuning = .full
    case "smoke":
        tuning = .smoke
    case let other:
        writeLine("--acute-grid 只接受 full、smoke（收到 \(other)）")
        exit(2)
    }
    applyUsers(&tuning, arguments)
    tuning.scenarios = AcuteVariantGrid.scenarios
    var holdout = tuning
    holdout.populationSeeds = tuning.populationSeeds == ReplayConfiguration.tuningSeeds
        ? ReplayConfiguration.holdoutSeeds
        : tuning.populationSeeds.map { $0 + 3 }
    let command = commandLine(arguments)
    writeLine("A3 网格：每组 \(tuning.populationSeeds.count * tuning.usersPerSeed) 人，校准 \(tuning.calibrationSimulations) 条……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await AcuteVariantGrid.run(tuning: tuning, holdout: holdout) { label, done, all in
        if done % 10 == 0 || done == all {
            writeLine("  \(label) \(done)/\(all)")
        }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.acuteVariantGrid(result, command: command)
    emit(generated, section: .p7AcuteGrid, arguments: arguments)
}

/// `--acute-round4`：T11 第四轮（裁定 R-P7-C12）。
func runAcuteRound4(arguments: [String]) async {
    var tuning: ReplayConfiguration
    var holdout: ReplayConfiguration
    var fresh: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full":
        tuning = .full
        holdout = .holdout
        fresh = .fresh
    case "smoke":
        tuning = .smoke
        holdout = .smoke
        holdout.populationSeeds = tuning.populationSeeds.map { $0 + 3 }
        fresh = .smoke
        fresh.populationSeeds = tuning.populationSeeds.map { $0 + 6 }
    case let other:
        writeLine("--acute-round4 只接受 full、smoke（收到 \(other)）")
        exit(2)
    }
    for index in [0, 1, 2] {
        var configuration = [tuning, holdout, fresh][index]
        configuration.scenarios = AcuteVariantGrid.scenarios
        applyUsers(&configuration, arguments)
        switch index {
        case 0: tuning = configuration
        case 1: holdout = configuration
        default: fresh = configuration
        }
    }
    let command = commandLine(arguments)
    writeLine("第四轮：三组各 \(tuning.populationSeeds.count * tuning.usersPerSeed) 人，校准 \(tuning.calibrationSimulations) 条……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await AcuteRound4.run(tuning: tuning, holdout: holdout, fresh: fresh) { label, done, all in
        if done % 10 == 0 || done == all {
            writeLine("  \(label) \(done)/\(all)")
        }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.acuteRound4(result, command: command)
    emit(generated, section: .p7AcuteRound4, arguments: arguments)
}

/// `--menstrual-grid`：V 表的预注册网格（阶段 7 Task 12）。
func runMenstrualGrid(arguments: [String]) async {
    var tuning: ReplayConfiguration
    var holdout: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full":
        tuning = .full
        holdout = .holdout
    case "smoke":
        tuning = .smoke
        holdout = .smoke
        holdout.populationSeeds = tuning.populationSeeds.map { $0 + 3 }
    case let other:
        writeLine("--menstrual-grid 只接受 full、smoke（收到 \(other)）")
        exit(2)
    }
    tuning.scenarios = MenstrualVariantGrid.scenarios
    holdout.scenarios = MenstrualVariantGrid.scenarios
    applyUsers(&tuning, arguments)
    applyUsers(&holdout, arguments)
    let variants = [MenstrualVariant.control] + MenstrualVariant.candidates
        + (arguments.contains("--no-what-if") ? [] : MenstrualVariant.approvedWhatIf)
    let command = commandLine(arguments)
    writeLine("月经网格：\(variants.count) 格 × 两组各 \(tuning.populationSeeds.count * tuning.usersPerSeed) 人，校准 \(tuning.calibrationSimulations) 条……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await MenstrualVariantGrid.run(tuning: tuning, holdout: holdout, variants: variants) { label, done, all in
        if done % 10 == 0 || done == all {
            writeLine("  \(label) \(done)/\(all)")
        }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.menstrualGrid(result, command: command)
    emit(generated, section: .p7MenstrualGrid, arguments: arguments)
}

/// `--menstrual-grid-2`：T12 第二次预注册的网格（裁定 R-P7-M13）。
func runMenstrualRecordsGrid(arguments: [String]) async {
    var selection: ReplayConfiguration
    var confirmation: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full":
        selection = .menstrualSelection
        confirmation = .menstrualConfirmation
    case "smoke":
        selection = .smoke
        confirmation = .smoke
        confirmation.populationSeeds = selection.populationSeeds.map { $0 + 3 }
    case let other:
        writeLine("--menstrual-grid-2 只接受 full、smoke（收到 \(other)）")
        exit(2)
    }
    selection.scenarios = MenstrualRecordsGrid.scenarios
    confirmation.scenarios = MenstrualRecordsGrid.scenarios
    applyUsers(&selection, arguments)
    applyUsers(&confirmation, arguments)
    let command = commandLine(arguments)
    writeLine("月经网格（第二次预注册）：每人 \(MenstrualRecordsGrid.runsPerUser) 次整段重跑 × 两组各 \(selection.populationSeeds.count * selection.usersPerSeed) 人，"
        + "校准 \(selection.calibrationSimulations) 条……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await MenstrualRecordsGrid.run(selection: selection, confirmation: confirmation) { label, done, all in
        if done % 10 == 0 || done == all {
            writeLine("  \(label) \(done)/\(all)")
        }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.menstrualRecordsGrid(result, command: command)
    emit(generated, section: .p7MenstrualRecords, arguments: arguments)
}

/// `--labels`：T15 的 W2 表（裁定 R-P7-H8）。
func runLabels(arguments: [String]) async {
    let preset = value(after: "--preset", in: arguments) ?? "full"
    var configuration: ReplayConfiguration
    let section: ReplayReport.Section
    switch preset {
    case "full":
        configuration = .full
        section = .p7Labels
    case "holdout":
        configuration = .holdout
        section = .p7LabelsHoldout
    case "smoke":
        configuration = .smoke
        section = .p7Labels
    case let other:
        writeLine("--labels 只接受 full、holdout、smoke（收到 \(other)）")
        exit(2)
    }
    configuration.scenarios = LabelVariantGrid.scenarios
    applyUsers(&configuration, arguments)
    let selected = value(after: "--selected", in: arguments).flatMap { id in LabelVariant.altitudeCells.first { $0.id == id } }
    let command = commandLine(arguments)
    writeLine("标签（W2）：\(LabelVariant.all.count) 格 × \(configuration.populationSeeds.count * configuration.usersPerSeed) 人……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await LabelVariantGrid.run(configuration) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.labelsMarkdown(result, command: command, section: section, selectedOnTuning: selected)
    emit(generated, section: section, arguments: arguments)
}

/// `--long-term-inference`：T17 的 AC 表（裁定 R-P7-H9）。
func runLongTermInference(arguments: [String]) async {
    let preset = value(after: "--preset", in: arguments) ?? "full"
    var configuration: ReplayConfiguration
    let section: ReplayReport.Section
    switch preset {
    case "full":
        configuration = .full
        section = .p7LongTermInference
    case "holdout":
        configuration = .holdout
        section = .p7LongTermInferenceHoldout
    case "smoke":
        configuration = .smoke
        section = .p7LongTermInference
    case let other:
        writeLine("--long-term-inference 只接受 full、holdout、smoke（收到 \(other)）")
        exit(2)
    }
    configuration.scenarios = LongTermInferenceGrid.scenarios
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    let selected = LongTermInferenceGrid.candidate(id: value(after: "--selected", in: arguments))
    let command = commandLine(arguments)
    let total = configuration.populationSeeds.count * configuration.usersPerSeed
    writeLine("长期层推断（AC）：\(LongTermInferenceGrid.candidateCount) 个候选 × \(total) 人……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await LongTermInferenceGrid.run(configuration) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.longTermInferenceMarkdown(result, command: command, section: section, selectedOnTuning: selected)
    emit(generated, section: section, arguments: arguments)
}

/// `--daytime-gate`：T13 的 X2 / X3 表（裁定 R-P7-H10）。
func runDaytimeGate(arguments: [String]) async {
    let preset = value(after: "--preset", in: arguments) ?? "full"
    var configuration: ReplayConfiguration
    let section: ReplayReport.Section
    switch preset {
    case "full":
        configuration = .full
        section = .p7DaytimeGate
    case "holdout":
        configuration = .holdout
        section = .p7DaytimeGateHoldout
    case "smoke":
        configuration = .smoke
        section = .p7DaytimeGate
    case let other:
        writeLine("--daytime-gate 只接受 full、holdout、smoke（收到 \(other)）")
        exit(2)
    }
    configuration.scenarios = DaytimeGateGrid.scenarios
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    let command = commandLine(arguments)
    writeLine("白天零步心率的门（X2）：生产与变体 × \(configuration.populationSeeds.count * configuration.usersPerSeed) 人……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await DaytimeGateGrid.run(configuration) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.daytimeGateMarkdown(result, command: command, section: section)
    emit(generated, section: section, arguments: arguments)
}

/// `--cardio`：T18 的 AD 表引擎部分与判定（裁定 R-P7-H11）。
func runCardio(arguments: [String]) async {
    let preset = value(after: "--preset", in: arguments) ?? "full"
    var configuration: ReplayConfiguration
    let section: ReplayReport.Section
    switch preset {
    case "full":
        configuration = .full
        section = .p7Cardio
    case "holdout":
        configuration = .holdout
        section = .p7CardioHoldout
    case "smoke":
        configuration = .smoke
        section = .p7Cardio
    case let other:
        writeLine("--cardio 只接受 full、holdout、smoke（收到 \(other)）")
        exit(2)
    }
    configuration.scenarios = CardioGrid.scenarios
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    let command = commandLine(arguments)
    writeLine("心肺通道（AD2）：\(configuration.populationSeeds.count * configuration.usersPerSeed) 人……")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await CardioGrid.run(configuration) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("完成，用时 \(clock.now - start)")
    let generated = ReplayReport.cardioMarkdown(result, command: command, section: section)
    emit(generated, section: section, arguments: arguments)
}

/// `--comparators`: AC-1's external comparator arms (preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`).
func runComparators(arguments: [String]) async {
    var tuning: ReplayConfiguration
    var holdout: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full":
        tuning = .full
        holdout = .holdout
    case "smoke":
        tuning = .smoke
        holdout = .smoke
        holdout.populationSeeds = tuning.populationSeeds.map { $0 + 3 }
    case let other:
        writeLine("--comparators accepts full or smoke (got \(other))")
        exit(2)
    }
    let scenarios: [ReplayScenario] = arguments.contains("--whoop-only") ? [.null, .acute] : ComparatorGrid.scenarios
    func prepare(_ configuration: inout ReplayConfiguration) {
        configuration.scenarios = scenarios
        configuration.levelFreezeCaps = []
        applyUsers(&configuration, arguments)
    }
    prepare(&tuning)
    prepare(&holdout)
    let command = commandLine(arguments)
    writeLine("AC-1 comparators: \(tuning.populationSeeds.count * tuning.usersPerSeed) users per seed set, "
        + "\(ComparatorGrid.panels(in: tuning).count) panel(s), \(tuning.calibrationSimulations) calibration paths…")
    let clock = ContinuousClock()
    let start = clock.now
    let result = await ComparatorGrid.run(tuning: tuning, holdout: holdout) { label, done, all in
        if done % 10 == 0 || done == all { writeLine("  \(label) \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    emit(ReplayReport.comparatorsMarkdown(result, command: command), section: .acComparators, arguments: arguments)
}

/// `--acute-gap`: the Apple acute-gap diagnosis (`AcuteGapDiagnostics`; candidates in
/// `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`).
func runAcuteGap(arguments: [String]) async {
    var configuration: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full": configuration = .full
    case "holdout": configuration = .holdout
    case "smoke": configuration = .smoke
    case let other:
        writeLine("--acute-gap accepts full, holdout or smoke (got \(other))")
        exit(2)
    }
    configuration.scenarios = arguments.contains("--whoop-only") ? [.null, .acute] : ComparatorGrid.scenarios
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    let command = commandLine(arguments)
    writeLine("Apple acute-gap diagnosis: \(configuration.populationSeeds.count * configuration.usersPerSeed) users, "
        + "\(ComparatorGrid.panels(in: configuration).count) panel(s), \(configuration.calibrationSimulations) calibration paths…")
    let clock = ContinuousClock()
    let start = clock.now
    let set = await AcuteGapDiagnostics.evaluate(configuration) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    emit(ReplayReport.acuteGapMarkdown(set, command: command), section: .acAppleGap, arguments: arguments)
}

/// `--realism`: the TS-6 realism variants that passed the gate beside production (section 40).
func runRealism(arguments: [String]) async {
    let name = value(after: "--preset", in: arguments) ?? "full"
    guard let preset = RealismReplay.Preset(rawValue: name) else {
        writeLine("--realism accepts full, holdout, apple or apple-holdout (got \(name))")
        exit(2)
    }
    guard let record = RealismGateRecord.current else {
        writeLine("--realism: the realism gate's record is not committed yet (preregistration section 4.5 item 6); nothing runs")
        exit(2)
    }
    let split = RealismReplay.split(preset.arms, record: record)
    var configuration = RealismReplay.configuration(preset, arms: split.run)
    applyUsers(&configuration, arguments)
    let section: ReplayReport.Section
    switch preset {
    case .full: section = .realism
    case .holdout: section = .realismHoldout
    case .apple: section = .realismApple
    case .appleHoldout: section = .realismAppleHoldout
    }
    let command = commandLine(arguments)
    writeLine("Realism replay (\(preset.rawValue)): \(configuration.populationSeeds.count * configuration.usersPerSeed) users, "
        + "arms \(split.run.map(\.id).joined(separator: ", ")) (\(configuration.scenarios.count) scenarios), "
        + "not run (gate): \(split.notRun.isEmpty ? "none" : split.notRun.map(\.id).joined(separator: ", "))…")
    let clock = ContinuousClock()
    let start = clock.now
    let results = await RealismReplay.run(configuration, arms: split.run, notRun: split.notRun) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    emit(ReplayReport.realismMarkdown(results, command: command, section: section), section: section, arguments: arguments)
}

/// `--level-shift`: RD-2's changepoint shadow (`LevelShiftEvaluation`; design note `docs/plans/2026-11-02-rd2-changepoint-shadow.md`).
func runLevelShift(arguments: [String]) async {
    var configuration: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full": configuration = .full
    case "holdout": configuration = .holdout
    case "smoke": configuration = .smoke
    case let other:
        writeLine("--level-shift accepts full, holdout or smoke (got \(other))")
        exit(2)
    }
    configuration.scenarios = arguments.contains("--whoop-only") ? [.null] : LevelShiftEvaluation.scenarios
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    let command = commandLine(arguments)
    writeLine("RD-2 changepoint shadow: \(configuration.populationSeeds.count * configuration.usersPerSeed) users, "
        + "\(LevelShiftEvaluation.panels(in: configuration).count) panel(s), \(LevelShiftInjection.allCases.count) steps, "
        + "\(configuration.calibrationSimulations) calibration paths…")
    let clock = ContinuousClock()
    let start = clock.now
    let set = await LevelShiftEvaluation.evaluate(configuration) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    emit(ReplayReport.levelShiftMarkdown(set, command: command), section: .rd2LevelShift, arguments: arguments)
}

/// `--daily-age`: the figure's daily age over the synthetic people (`DailyAgeEvaluation`; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md`).
func runDailyAge(arguments: [String]) async {
    var configuration: ReplayConfiguration
    switch value(after: "--preset", in: arguments) ?? "full" {
    case "full": configuration = .full
    case "holdout": configuration = .holdout
    case "smoke": configuration = .smoke
    case let other:
        writeLine("--daily-age accepts full, holdout or smoke (got \(other))")
        exit(2)
    }
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    var panels = DailyAgeEvaluation.Panel.allCases
    if arguments.contains("--apple-only") { panels.removeAll { !$0.isApple } }
    if arguments.contains("--no-realism") { panels.removeAll(where: \.isRealism) }
    let command = commandLine(arguments)
    writeLine("Daily age preview: \(configuration.populationSeeds.count * configuration.usersPerSeed) users, panels "
        + panels.map(\.rawValue).joined(separator: ", ") + ", \(configuration.calibrationSimulations) calibration paths…")
    let clock = ContinuousClock()
    let start = clock.now
    let set = await DailyAgeEvaluation.evaluate(configuration, panels: panels) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    emit(ReplayReport.dailyAgeMarkdown(set, command: command), section: .dailyAge, arguments: arguments)
}

/// `--picture-combinations`: the picture-combinations preregistration's run (`PictureCombinationsEvaluation`; preregistration
/// `docs/plans/2026-11-10-picture-combinations-preregistration.md`, a draft: not to be run before Roger approves it).
func runPictureCombinations(arguments: [String]) async {
    // A speed bump for the preregistration's hard rule: no candidate runs over the populations before Roger fills in the draft's
    // Approval line. The flag is given only by the commands of its section E, after that approval.
    guard arguments.contains("--approved") else {
        writeLine("--picture-combinations runs the candidates of a DRAFT preregistration "
            + "(docs/plans/2026-11-10-picture-combinations-preregistration.md). Add --approved only once Roger has filled in "
            + "its Approval line.")
        exit(2)
    }
    var configuration: ReplayConfiguration
    let preset = value(after: "--preset", in: arguments) ?? "full"
    switch preset {
    case "full": configuration = .full
    case "holdout": configuration = .holdout
    case "smoke": configuration = .smoke
    case let other:
        writeLine("--picture-combinations accepts full, holdout or smoke (got \(other))")
        exit(2)
    }
    var confirming: PictureSelection?
    if let argument = value(after: "--selected", in: arguments) {
        guard let parsed = PictureSelection(argument: argument) else {
            writeLine("--selected takes <A id>,<B id>,<C id>, for example G5,R7,C1 (got \(argument))")
            exit(2)
        }
        confirming = parsed
    }
    if preset == "holdout", confirming == nil {
        writeLine("--preset holdout confirms the tuning seeds' selection: give it with --selected <A>,<B>,<C>")
        exit(2)
    }
    configuration.levelFreezeCaps = []
    applyUsers(&configuration, arguments)
    var panels = DailyAgeEvaluation.Panel.allCases
    if arguments.contains("--apple-only") { panels.removeAll { !$0.isApple } }
    if arguments.contains("--no-realism") { panels.removeAll(where: \.isRealism) }
    let command = commandLine(arguments)
    writeLine("Picture combinations: \(configuration.populationSeeds.count * configuration.usersPerSeed) users, panels "
        + panels.map(\.rawValue).joined(separator: ", ") + "…")
    let clock = ContinuousClock()
    let start = clock.now
    let set = await PictureCombinationsEvaluation.evaluate(configuration, panels: panels) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    let section: ReplayReport.Section = confirming == nil ? .pictureCombinations : .pictureCombinationsHoldout
    emit(ReplayReport.pictureCombinationsMarkdown(set, command: command, confirming: confirming), section: section, arguments: arguments)
}

/// `--apple-acute-gap`: the Apple acute-gap grid (`AppleAcuteGapGrid`; preregistration
/// `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`).
func runAppleAcuteGap(arguments: [String]) async {
    let preset = value(after: "--preset", in: arguments) ?? "full"
    guard var configuration = AppleAcuteGapGrid.configuration(preset: preset) else {
        writeLine("--apple-acute-gap accepts full, holdout, apple-gap-fresh or smoke (got \(preset))")
        exit(2)
    }
    applyUsers(&configuration, arguments)
    let command = commandLine(arguments)
    let clock = ContinuousClock()
    let start = clock.now
    let users = configuration.populationSeeds.count * configuration.usersPerSeed
    if preset == "full" || preset == "smoke" {
        writeLine("Apple acute-gap grid (\(preset)): \(users) users, \(AppleAcuteGapCell.grid.count) cells × "
            + "\(AppleAcuteGapGrid.scenarios.count) scenarios, \(configuration.calibrationSimulations) calibration paths…")
        let set = await AppleAcuteGapGrid.runTuning(configuration) { stage, done, all in
            if done % 10 == 0 || done == all { writeLine("  \(stage) \(done)/\(all)") }
        }
        writeLine("done in \(clock.now - start)")
        emit(ReplayReport.appleAcuteGapGridMarkdown(set, command: command), section: .appleAcuteGapGrid, arguments: arguments)
        return
    }
    let section: ReplayReport.Section = preset == "holdout" ? .appleAcuteGapHoldout : .appleAcuteGapFresh
    var selectedID = value(after: "--selected", in: arguments)
    if selectedID == nil, let output = value(after: "--output", in: arguments),
       let document = try? String(contentsOf: URL(fileURLWithPath: output), encoding: .utf8) {
        selectedID = ReplayReport.appleAcuteGapSelectedCellID(in: document)
    }
    guard let selectedID else {
        writeLine("--apple-acute-gap --preset \(preset): no selected cell. Run --preset full with the same --output first, or pass "
            + "--selected <cell id> (or none).")
        exit(2)
    }
    if selectedID == "none" {
        writeLine("The tuning seeds selected no cell: nothing to confirm; the \(preset) seeds are not read.")
        emit(ReplayReport.appleAcuteGapNothingToConfirm(command: command, section: section), section: section, arguments: arguments)
        return
    }
    guard let selected = AppleAcuteGapCell.cell(id: selectedID), selected != .c0 else {
        writeLine("--selected: unknown cell id \(selectedID)")
        exit(2)
    }
    writeLine("Apple acute-gap confirmation (\(preset)): C0 and \(selected.id), \(users) users, "
        + "\(configuration.calibrationSimulations) calibration paths…")
    let set = await AppleAcuteGapGrid.evaluate(configuration, cells: [.c0, selected]) { done, all in
        if done % 10 == 0 || done == all { writeLine("  \(done)/\(all)") }
    }
    writeLine("done in \(clock.now - start)")
    emit(
        ReplayReport.appleAcuteGapConfirmationMarkdown(set, selected: selected, command: command, section: section),
        section: section, arguments: arguments
    )
}
