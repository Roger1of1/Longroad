import AgeEngine
import Foundation
import ModelEngine
import SceneEngine
import VitalsCore

/// 核对报告的入口：一份 `InspectDataset` → 一篇 Markdown。纯函数、确定性（不读时钟，不读 Mac 的时区与语言；
/// 时刻按记录自带的偏移显示），同一份库两次生成逐字相同。
///
/// 章节（顺序固定，标题是测试断言的锚点）：
/// 1. 数据覆盖　2. 第 0 项：WHOOP 周期模型方向　3. 引擎全量重放　4. 各特征的真实分布
/// 5. 年龄（按周重算）　6. 精神预报与活动识别的校准材料　7. 降级事件直方图
public enum InspectReport {

    /// 七个章节的标题（`## ` 之后的文字），顺序即报告顺序。
    public static let sectionTitles = [
        "1. 数据覆盖",
        "2. 第 0 项：WHOOP 周期模型方向",
        "3. 引擎全量重放",
        "4. 各特征的真实分布",
        "5. 年龄（按周重算）",
        "6. 精神预报与活动识别的校准材料",
        "7. 降级事件直方图",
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
        ]
        return sections.joined(separator: "\n\n") + "\n"
    }

    static func header(_ analysis: InspectAnalysis) -> String {
        let dataset = analysis.dataset
        let source = dataset.source
        var lines = ["# DualVitals 真实数据核对报告", ""]
        lines.append("- 库：\(source.directory.map { "`\($0)`" } ?? "（内存库）")；\(source.openMode)。")
        lines.append(
            source.hasWAL
                ? "- WAL：在（`default.store-wal`\(source.hasSHM ? " 与 `-shm`" : "")一并读入）。"
                : "- ⚠ WAL：**缺**。拷贝时没拿到 `default.store-wal`，SQLite 只读主文件：最后一次 checkpoint 之后的写入不在本报告里。"
                    + "手机上先把 DualVitals 从后台划掉再拷，或重跑 `tools/pull-device-store.sh`。"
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
        lines.append("- 种子：\(analysis.seed)（来源：\(analysis.seedNote)）。")
        lines.append(
            "- 月经锚点：" + (analysis.anchor.map { "快照里有（\($0.periodStarts.count) 个经期起点，周期 \(InspectFormat.number($0.cycleLengthDays, 0)) 天）" } ?? "无")
                + "。"
        )
        lines.append("- 版本：ModelEngine \(ModelEngine.version)、AgeEngine \(AgeEngine.version)、SceneEngine \(SceneEngine.version)。")
        lines.append("- 第 0 项结论：**\(analysis.cycleAudit.verdict.rawValue)**（详见第 2 节）。")
        return lines.joined(separator: "\n")
    }
}
