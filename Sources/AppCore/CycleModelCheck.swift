import Foundation
import VitalsCore

/// 调试页的「周期模型核对」（`docs/field-validation.md` 第 0 项）：用 app 自己入库的 cycle / sleep / recovery 逐条回答第 0 项的
/// 几个是非题，免得每天早上开电脑跑 `whoop_probe.py`。纯函数。
///
/// 只核对**入库后**的关系（`CycleSelection` / `DayBoundary` 实际看到的东西）；`/v2/cycle` 原始返回的排列顺序看不到（入库不留顺序），
/// 那一条仍用 `whoop_probe.py raw` 看。
///
/// 判定口径与实现一致：
/// - 「进行中周期」= `CycleSelection.latest`（start 最大，不看开闭）；「上一周期」= `CycleSelection.previous`。
/// - 「昨夜主睡眠」= 非小睡里 `end` 最晚的一条。
/// - 时间相等的容差 = `DayBoundary.onsetTolerance`（30 分钟）。
public enum CycleModelCheck {

    public static func rows(
        cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord], timeZone: TimeZone
    ) -> [DebugRow] {
        guard let current = CycleSelection.latest(in: cycles) else {
            return [DebugRow(label: "周期", value: "库里还没有周期（WHOOP 未连接或尚未拉取）")]
        }
        var rows: [DebugRow] = [
            DebugRow(
                label: "最新周期",
                value: "\(current.cycleID.rawValue)　start \(DebugDigest.timestamp(current.start, timeZone: timeZone))　"
                    + "end \(current.end.map { DebugDigest.timestamp($0, timeZone: timeZone) } ?? "null（进行中）")"
            ),
            DebugRow(
                label: "最新周期的 score_state / strain / updated_at",
                value: "\(current.scoreState.rawValue) / \(current.strain.map { DebugDigest.number($0, 1) } ?? "—") / "
                    + DebugDigest.timestamp(current.updatedAt, timeZone: timeZone)
            ),
            DebugRow(label: "最新周期是否进行中（end == null）", value: DebugDigest.yesNo(current.isOpen), verdict: current.isOpen),
        ]
        let previous = CycleSelection.previous(in: cycles, before: current)
        if let previous {
            rows.append(DebugRow(
                label: "上一周期",
                value: "\(previous.cycleID.rawValue)　start \(DebugDigest.timestamp(previous.start, timeZone: timeZone))　"
                    + "end \(previous.end.map { DebugDigest.timestamp($0, timeZone: timeZone) } ?? "null")"
            ))
        }

        guard let mainSleep = sleeps.filter({ !$0.isNap }).max(by: { $0.end < $1.end }) else {
            rows.append(DebugRow(label: "昨夜主睡眠", value: "库里没有非小睡的睡眠记录"))
            return rows
        }
        rows.append(DebugRow(
            label: "昨夜主睡眠",
            value: "\(mainSleep.sleepID.rawValue)　start \(DebugDigest.timestamp(mainSleep.start, timeZone: timeZone))　"
                + "end \(DebugDigest.timestamp(mainSleep.end, timeZone: timeZone))"
        ))

        let startGap = current.start.timeIntervalSince(mainSleep.start)
        rows.append(DebugRow(
            label: "最新周期 start − 主睡眠 start",
            value: minutes(startGap),
            verdict: abs(startGap) <= DayBoundary.onsetTolerance
        ))
        if let previousEnd = previous?.end {
            let endGap = previousEnd.timeIntervalSince(mainSleep.start)
            rows.append(DebugRow(
                label: "上一周期 end − 主睡眠 start",
                value: minutes(endGap),
                verdict: abs(endGap) <= DayBoundary.onsetTolerance
            ))
        }

        if let recovery = recoveries[current.cycleID] {
            rows.append(DebugRow(
                label: "最新周期 recovery",
                value: "\(recovery.scoreState.rawValue)　sleep_id \(recovery.sleepID.rawValue)"
            ))
            rows.append(DebugRow(
                label: "最新周期 recovery 的 sleep_id == 昨夜主睡眠",
                value: DebugDigest.yesNo(recovery.sleepID == mainSleep.sleepID),
                verdict: recovery.sleepID == mainSleep.sleepID
            ))
        } else {
            rows.append(DebugRow(label: "最新周期 recovery", value: "库里没有（404 或尚未拉取）"))
        }

        if let previous, let recovery = recoveries[previous.cycleID] {
            rows.append(DebugRow(label: "上一周期 recovery 指向", value: night(of: recovery.sleepID, previous: previous, mainSleep: mainSleep, sleeps: sleeps)))
        }
        return rows
    }

    /// 上一周期的 recovery 指向哪一夜：前夜（该周期首那一觉，文档模型）/ 昨夜（该周期末那一觉，相反模型）/ 其它。
    static func night(of sleepID: SleepID, previous: CycleRecord, mainSleep: SleepRecord, sleeps: [SleepRecord]) -> String {
        if sleepID == mainSleep.sleepID {
            return "昨夜（该周期末那一觉）：\(sleepID.rawValue)"
        }
        if let sleep = sleeps.first(where: { $0.sleepID == sleepID }),
           abs(sleep.start.timeIntervalSince(previous.start)) <= DayBoundary.onsetTolerance {
            return "前夜（该周期首那一觉）：\(sleepID.rawValue)"
        }
        return "其它：\(sleepID.rawValue)"
    }

    static func minutes(_ seconds: TimeInterval) -> String {
        DebugDigest.number(seconds / 60, 1) + " 分钟"
    }
}
