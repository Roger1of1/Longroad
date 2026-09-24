import Foundation
import ModelEngine

/// 确认层冻结上限的变体（控制者裁定 R4-5-1）：规格 7.1「CUSUM 统计量 > 0 期间冻结 DLM 水平更新」加上限 L——本段统计量连续 > 0
/// 的第 1…L 天冻结，第 L + 1 天起水平恢复更新；统计量照常累积，报红规则不变。L = ∞ 是 2.6.0 的规则。
///
/// 不能像 `CUSUMVariant` 那样在同一轨迹上离线重算：上限改的是 DLM 的水平，经趋势斜率进长期层、经一步预测似然进 δ_level 重选，
/// 离线重算等于把引擎重写一遍。所以每个变体让引擎按该 L 整段重跑（`UserReplay.run(freezeCap:)`，只改 `levelFreezeCapDays`，
/// 建行、打标签、种子与校准预算全部相同）。实验室自己只按轨迹重算「哪几天冻结」（`frozenDays`，计数用），常驻测试拿 SpO2
/// 水平（单水平块：冻结日与前一日逐位相同）逐夜核对引擎确实这样冻。
/// 确认层（统计量、越阈、确认、门）不读 DLM，所以各变体的红色与感染检出在构造上相同——报告照样按各变体自己的轨迹算，不假设。
public struct LevelFreezeCapVariant: Sendable, Hashable, Comparable {
    /// L（天）；nil = 不设上限（2.6.0）。
    public let capDays: Int?

    public init(capDays: Int?) {
        precondition(capDays.map { $0 >= 0 } ?? true, "冻结上限必须 ≥ 0 天（nil = 不设上限）")
        self.capDays = capDays
    }

    /// 裁定书给的候选：10–28 天里的四档与现行 ∞。
    public static let catalog: [LevelFreezeCapVariant] = [10, 14, 21, 28, nil].map(LevelFreezeCapVariant.init)

    public var name: String {
        capDays.map { "L = \($0) 天" } ?? "L = ∞（2.6.0）"
    }

    /// 按 L 升序，∞ 在最后。
    public static func < (lhs: LevelFreezeCapVariant, rhs: LevelFreezeCapVariant) -> Bool {
        (lhs.capDays ?? Int.max) < (rhs.capDays ?? Int.max)
    }

    /// 逐日的「本段统计量连续 > 0 的第几天」（不在段内为 0），与 `CUSUMState.positiveStreakDays` 同一规则、按轨迹独立重算：
    /// 确认层激活的日子，统计量（`cusumStatistic`，红色当夜是清零前的值）> 0 就加一、否则归零；缺失夜照计（日历天）；
    /// 当天 CUSUM 步之前的清零（`resetBeforeStep`：连续缺失重置、R3 撤销）与红色当夜之后的清零都让下一段从 1 起。
    /// 确认层未激活的日子引擎不推进统计量，这里记 0、计数原样保留（未激活只在冷启动期，那时统计量本来就是 0）。
    public static func positiveStreaks(in days: [DayTrace]) -> [Int] {
        var streak = 0
        return days.map { day in
            if day.resetBeforeStep {
                streak = 0
            }
            guard day.layers.acuteCUSUM else { return 0 }
            streak = day.cusumStatistic > 0 ? streak + 1 : 0
            let today = streak
            if day.cusumIsRed {
                streak = 0
            }
            return today
        }
    }

    /// 各段的长度（天）：`positiveStreaks` 里每段达到的最大值，末尾未结束的段按已有天数计。与 L 无关。
    public static func streakLengths(in days: [DayTrace]) -> [Int] {
        var lengths: [Int] = []
        var previous = 0
        for streak in positiveStreaks(in: days) {
            if previous > 0, streak <= previous {
                lengths.append(previous)
            }
            previous = streak
        }
        if previous > 0 {
            lengths.append(previous)
        }
        return lengths
    }

    /// 这个 L 下每天五个 WHOOP 生理特征（含睡眠 RHR）的水平是否冻结：确认层激活、统计量 > 0、且本段第几天 ≤ L。
    public func frozenDays(in days: [DayTrace]) -> [Bool] {
        zip(days, Self.positiveStreaks(in: days)).map { day, streak in
            day.layers.acuteCUSUM && day.cusumStatistic > 0 && (capDays.map { streak <= $0 } ?? true)
        }
    }
}
