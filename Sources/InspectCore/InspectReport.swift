import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import SceneEngine
import VitalsCore

/// 核对报告的入口：一份 `InspectDataset` → 一篇 Markdown。纯函数、确定性（不读时钟，不读 Mac 的时区、语言与地区；
/// 时刻按记录自带的偏移显示；设备地区只经 `InspectOptions.deviceRegion` 传入），同一份库与同一组选项两次生成逐字相同。
///
/// 章节（顺序固定，标题是测试断言的锚点）：
/// 1. 数据覆盖　2. 第 0 项：WHOOP 周期模型方向　3. 引擎全量重放　4. 各特征的真实分布
/// 5. 年龄（按周重算）　6. 精神预报与活动识别的校准材料　7. 降级事件直方图
/// 8. SRI 与漏戴（阶段 7 Task 6）　9. 急性刻度诊断（阶段 7 Task 10）　10. 周期相位与门控（阶段 7 Task 12）　11. 跨源偏移与白天心率（阶段 7 Task 5）
/// 12. 数据产品分布（阶段 7 Task 19 起）　13. Apple 夜间来源（车道 I）——第 8–13 节的编号由阶段 7 计划第 2 节按任务预留。
/// 14. Apple night quality in shadow (research DQ-1, 2 November 2026).　15. Cycle temperature shift in shadow (research CY-1,
/// 2 November 2026).　16. Unlabelled level shifts in shadow (research RD-2, 3 November 2026).　17. The figure's daily age in shadow
/// (rule A, adopted on 10 November 2026; the real-data check before any UI).
public enum InspectReport {

    /// 各章节的标题（`## ` 之后的文字），顺序即报告顺序。
    public static let sectionTitles: [String] = [
        "1. 数据覆盖",
        "2. 第 0 项：WHOOP 周期模型方向",
        "3. 引擎全量重放",
        "4. 各特征的真实分布",
        "5. 年龄（按周重算）",
        "6. 精神预报与活动识别的校准材料",
        "7. 降级事件直方图",
        SleepRegularitySection.title,
        "9. 急性刻度诊断",
        MenstrualCycleSection.title,
        "11. 跨源偏移与白天心率",
        "12. 数据产品分布",
        String(AppleNightsSection.title.dropFirst(3)),
        String(AppleNightShadowSection.title.dropFirst(3)),
        String(CycleTemperatureShadowSection.title.dropFirst(3)),
        String(LevelShiftShadowSection.title.dropFirst(3)),
        String(FigureAgeSection.title.dropFirst(3)),
    ]

    public static func markdown(dataset: InspectDataset, options: InspectOptions = InspectOptions()) -> String {
        let analysis = InspectAnalysis(dataset: dataset, options: options)
        let sections = [
            header(analysis),
            CoverageSection.render(analysis),
            CycleModelSection.render(analysis),
            EngineReplaySection.render(analysis),
            FeatureDistributionSection.render(analysis),
            AgeSection.render(analysis),
            ForecastSection.render(analysis),
            DegradationSection.render(analysis),
            SleepRegularitySection.render(analysis),
            AcuteScaleSection.render(analysis),
            MenstrualCycleSection.render(analysis),
            CrossSourceSection.render(analysis),
            DataProductSection.render(analysis),
            AppleNightsSection.render(analysis),
            AppleNightShadowSection.render(analysis),
            CycleTemperatureShadowSection.render(analysis),
            LevelShiftShadowSection.render(analysis),
            FigureAgeSection.render(analysis),
        ]
        return sections.joined(separator: "\n\n") + "\n"
    }

    static func header(_ analysis: InspectAnalysis) -> String {
        let dataset = analysis.dataset
        let source = dataset.source
        var lines = ["# Longroad 真实数据核对报告", ""]
        lines.append("- 库：\(source.directory.map { "`\($0)`" } ?? "（内存库）")；\(source.openMode)。")
        lines.append(
            source.hasWAL
                ? "- WAL：在（`default.store-wal`\(source.hasSHM ? " 与 `-shm`" : "")一并读入）。"
                : "- ⚠ WAL：**缺**。拷贝时没拿到 `default.store-wal`，SQLite 只读主文件：最后一次 checkpoint 之后的写入不在本报告里。"
                    + "手机上先把 Longroad 从后台划掉再拷，或重跑 `tools/pull-device-store.sh`。"
        )
        lines.append("- schema 标记：\(source.schemaMarker ?? "缺")。")
        if let stored = dataset.storedSnapshot {
            if let snapshot = stored.snapshot {
                lines.append(
                    "- 库里的引擎快照：引擎 \(stored.engineVersion)（当前 \(ModelEngine.version)"
                        + (stored.engineVersion == ModelEngine.version ? "" : "，**版本不同**：手机上的输出与本次重放可能不一致")
                        + "），最后处理第 \(snapshot.lastDayIndex) 行（周期 \(snapshot.lastCycleID?.rawValue ?? "—")），校准预算 \(snapshot.calibrationSimulations)。"
                )
            } else {
                lines.append("- 库里的引擎快照：引擎 \(stored.engineVersion)，**解不开**（\(stored.decodeError ?? "未知原因")）。")
            }
        } else {
            lines.append("- 库里的引擎快照：没有（引擎还没在手机上跑过）。")
        }
        if let profile = analysis.profile {
            lines.append(
                "- 档案：\(profile.sex == .female ? "女" : "男")，\(InspectFormat.number(profile.ageYears, 0)) 岁，"
                    + "规律训练者 \(InspectFormat.yesNo(profile.isRegularlyTrained))，"
                    + "经期中位长度 \(InspectFormat.optional(profile.menstrualCycleLengthDays, 0)) 天（来源：\(analysis.profileNote)）。"
            )
        } else {
            lines.append("- 档案：\(analysis.profileNote)。")
        }
        lines.append(contentsOf: settingsLines(analysis))
        lines.append("- 种子：\(analysis.seed)（来源：\(analysis.seedNote)）。")
        lines.append(
            "- 月经锚点：" + (analysis.anchor.map { "快照里有（\($0.periodStarts.count) 个经期起点，周期 \(InspectFormat.number($0.cycleLengthDays, 0)) 天）" } ?? "无")
                + "。"
        )
        lines.append("- 版本：ModelEngine \(ModelEngine.version)、AgeEngine \(AgeEngine.version)、SceneEngine \(SceneEngine.version)。")
        lines.append("- 第 0 项结论：**\(analysis.cycleAudit.verdict.rawValue)**（详见第 2 节）。")
        return lines.joined(separator: "\n")
    }

    /// 报告头里「用户设置」几行：设置从哪读的、建行用的假日区域、WHOOP 换设备时刻；有 Apple 换表或换过夜间来源时各加一行。
    static func settingsLines(_ analysis: InspectAnalysis) -> [String] {
        let fileName = "`\(InspectSettings.plistFileName)`"
        let settingsLine: String
        switch analysis.dataset.settings.origin {
        case .plist(let path):
            settingsLine = "- 用户设置：读自 `\(path)`（App Group UserDefaults 的 `\(ProfileSettings.defaultsKey)`，与手机同一份）。"
        case .plistWithoutProfile(let path):
            settingsLine = "- 用户设置：`\(path)` 里没有 `\(ProfileSettings.defaultsKey)`（设置页从没保存过）：按默认设置，与手机相同。"
        case .unreadable(let path, let reason):
            settingsLine = "- ⚠ 用户设置：`\(path)` 读不出（\(reason)）：按默认设置，**可能与手机不同**。重跑 `tools/pull-device-store.sh` 再拷一次。"
        case .missing(let searched):
            settingsLine = "- ⚠ 用户设置：**没有** \(fileName)（找过 \(searched.map { "`\($0)`" }.joined(separator: "、"))）："
                + "按默认设置——假日区域跟随设备地区、没有换设备日期、VO2 max 未校准，**可能与手机不同**。"
                + "`tools/pull-device-store.sh` 会把它与库一起拷下来；也可用 `--settings <plist>` 指定。"
        case .notProvided:
            settingsLine = "- 用户设置：未提供（直接读内存库）：按默认设置。"
        }
        return [settingsLine, holidayLine(analysis), hardwareChangeLine(analysis)] + appleWatchChangeLines(analysis)
            + nightSourceSwitchLines(analysis)
    }

    /// 车道 I T32 缺口 ②：换夜间来源的时间线（库里的 `nightSourceSwitch` 事件）。周期与睡眠已按它只留生效来源；每次换的生效时刻进建行的
    /// 硬件更换。没换过就不出这一行。
    static func nightSourceSwitchLines(_ analysis: InspectAnalysis) -> [String] {
        let switches = analysis.dataset.nightSourceTimeline.switches
        guard !switches.isEmpty else { return [] }
        let rows = analysis.rows
        let items = switches.map { change -> String in
            let (index, when) = locate(change.at, in: rows)
            let move = "\(sourceName(change.from)) → \(sourceName(change.to))"
            return index.map { "\(when) \(move) → 第 \($0) 行（周期 \(rows[$0].cycleID.rawValue)）" } ?? "\(when) \(move)（新来源还没有夜）"
        }
        return ["- 换夜间来源（建行时标 `hardwareChanged`，之前与之后各只留当时来源的周期）：" + items.joined(separator: "；") + "。"]
    }

    static func sourceName(_ source: NightSource) -> String {
        switch source {
        case .whoop: "WHOOP"
        case .appleWatch: "Apple Watch"
        }
    }

    /// 车道 I：库里 Apple 夜合成出的换表时刻（主睡眠心率样本的手表型号变了，R-P7-I16），与登记的 WHOOP 更换一起进建行；没有就不出这一行。
    static func appleWatchChangeLines(_ analysis: InspectAnalysis) -> [String] {
        guard !analysis.appleWatchChanges.isEmpty else { return [] }
        let rows = analysis.rows
        let items = analysis.appleWatchChanges.map { change -> String in
            let (index, when) = locate(change, in: rows)
            return index.map { "\(when) → 第 \($0) 行（周期 \(rows[$0].cycleID.rawValue)）" } ?? "\(when)（晚于库里最后一行）"
        }
        return ["- Apple 换表（自动检测，建行时标 `hardwareChanged`）：" + items.joined(separator: "；") + "。"]
    }

    static func holidayLine(_ analysis: InspectAnalysis) -> String {
        let region = analysis.holidayRegion
        let source: String
        if let chosen = analysis.settings.lifeTableRegion {
            source = chosen.uppercased() == region
                ? "设置页选的"
                : "设置页选的 \(chosen) 不在可用集合里，按没选处理：" + deviceRegionText(analysis.options.deviceRegion)
        } else {
            source = "设置页没选，跟随设备地区：" + deviceRegionText(analysis.options.deviceRegion)
        }
        let table: String
        if region == HolidayCalendar.weekdayOnlyRegion {
            table = "只判星期（不认公共假日与调休，与 ModelEngine 2.3.0 同口径）"
        } else if analysis.holidays.region != region {
            table = "⚠ 内置表读取失败，按只判星期"
        } else if let rule = analysis.holidays.rule {
            table = "按规则生成（\(rule.identifier)，\(rule.firstYear) 年起每一年）"
        } else {
            let years = analysis.holidays.coveredYears.sorted()
            table = "内置表覆盖 " + (years.first.map { first in "\(first)–\(years.last ?? first)" } ?? "（空）")
        }
        return "- 假日区域（工作日二值项与 WEEKEND 标签）：**\(region)**（\(source)）；\(table)。"
    }

    static func deviceRegionText(_ deviceRegion: InspectOptions.DeviceRegion?) -> String {
        guard let deviceRegion else {
            return "没有设备地区（这台 Mac 也没设地区，且没给 `--region`），落到 WORLD"
        }
        switch deviceRegion.source {
        case .commandLine:
            return "\(deviceRegion.code)（命令行 `--region`）"
        case .thisMac:
            return "\(deviceRegion.code)——Mac 读不到手机的地区设置，这里取**这台 Mac** 的地区；手机的地区不同时用 `--region <XX>` 指定"
        }
    }

    static func hardwareChangeLine(_ analysis: InspectAnalysis) -> String {
        let changes = analysis.settings.whoopHardwareChanges.sorted()
        guard !changes.isEmpty else { return "- WHOOP 换设备日期：无（设置里没有登记）。" }
        let rows = analysis.rows
        let items = changes.map { change -> String in
            let (index, when) = locate(change, in: rows)
            guard let index else { return "\(when)（晚于库里最后一行，暂不标）" }
            guard index > 0 else { return "\(when)（落在第 0 行：库里没有旧设备的夜，不标）" }
            return "\(when) → 第 \(index) 行（周期 \(rows[index].cycleID.rawValue)）"
        }
        return "- WHOOP 换设备日期（建行时标 `hardwareChanged`）：" + items.joined(separator: "；") + "。"
    }

    /// 时刻 `date` 落在哪一行（第一行 `cycleStart ≥ date`；没有就是 nil），连同按那一行的时区（没有就按最后一行）写出的时刻。
    /// 换设备、换表、换夜间来源三行共用。
    static func locate(_ date: Date, in rows: [FeatureRow]) -> (index: Int?, when: String) {
        let index = rows.firstIndex(where: { $0.cycleStart >= date })
        let offset = index.map { rows[$0].timezoneOffset } ?? rows.last?.timezoneOffset ?? 0
        return (index, InspectFormat.timestamp(date, offset: offset))
    }
}
