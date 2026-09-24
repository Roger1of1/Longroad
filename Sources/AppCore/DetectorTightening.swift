import Foundation

/// PPV 收紧（规格 7.4「每条通知自带"有用 / 无关"两个通知动作，滚动估计实际 PPV，PPV < 50% 的检测器自动收紧阈值」；
/// 阶段 4 Task 12 规则 D）。纯函数：只看反馈事件本身，不存状态——同一批反馈折叠出同一组级别。
///
/// 每层独立、按反馈时刻折叠：
/// - 同一条通知反馈多次只算最后一次（改主意以后者为准，位置按最后那次的时刻）；
/// - 窗口 = 上次收紧之后最近 10 条（`Tightening.windowSize`，更早的滚出）；
/// - 窗口 ≥ 6 条且有用率 < 0.5、距上次收紧 ≥ 56 天、未到 2 级 → 升一级并清窗；
/// - 只收紧、不自动放宽（放宽要人裁，规格 7.4 只写了「自动收紧」）。
/// 级别的用法：急性统计量 ≥ (1 + 0.25 L) × h（`AcutePushPolicy`）；长期 |Δ| ≥ (1 + 0.5 L) × MCID、行为 P ≥ [0.95, 0.975, 0.99][L]
///（`WeeklyDigestPolicy`）。
public enum DetectorTightening {

    /// 每层（三层都在字典里）的收紧级 0…2。
    public static func levels(feedback: [NotificationFeedback]) -> [NotificationLayer: Int] {
        var latest: [String: NotificationFeedback] = [:]
        for item in feedback {
            if let existing = latest[item.notificationID], existing.at > item.at { continue }
            latest[item.notificationID] = item
        }
        let ordered = latest.values.sorted { lhs, rhs in
            lhs.at != rhs.at ? lhs.at < rhs.at : lhs.notificationID < rhs.notificationID
        }
        var result: [NotificationLayer: Int] = [:]
        for layer in NotificationLayer.allCases {
            result[layer] = level(ordered.filter { $0.layer == layer })
        }
        return result
    }

    // MARK: - 私有

    private static func level(_ feedback: [NotificationFeedback]) -> Int {
        let constants = AppCoreConstants.Notification.Tightening.self
        let minimumInterval = TimeInterval(constants.minimumIntervalDays) * 86_400
        var level = 0
        var window: [Bool] = []
        var lastTightenedAt: Date?
        for item in feedback {
            window.append(item.useful)
            if window.count > constants.windowSize {
                window.removeFirst(window.count - constants.windowSize)
            }
            guard level < constants.maximumLevel, window.count >= constants.minimumFeedback else { continue }
            let usefulRate = Double(window.filter { $0 }.count) / Double(window.count)
            let spaced = lastTightenedAt.map { item.at.timeIntervalSince($0) >= minimumInterval } ?? true
            if usefulRate < constants.usefulRateFloor && spaced {
                level += 1
                lastTightenedAt = item.at
                window.removeAll()
            }
        }
        return level
    }
}
