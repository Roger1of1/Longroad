import Foundation
import ModelEngine
import VitalsCore

/// 急性红色的推送决定（规格 7.1 推送规则、7.4 推送通道；阶段 4 Task 12 规则 A）。纯函数：同一输入逐位相同，时刻与日历由调用方给。
///
/// 引擎只逐夜输出 `cusumIsRed`（红后清零、持续病程约每 3–4 天再红一次）；「红色后同一事件 7 天内最多再报 1 次升级」归这里：
///
/// 1. **事件分段**：红夜与上一个红夜（按行下标）相隔 > 7 天 → 新事件，否则同一事件（链式）。被抑制、被日闸挡下的红夜照样是红夜，
///    照样把事件连起来——它们只是没送出。
/// 2. **首推**：事件里还没有任何送出的红夜 → `acuteInitial`。所以抑制解除后，同一事件的下一个红夜按首推发。
/// 3. **升级**：以首推日 p0 为锚，W_j = (p0 + 7(j−1), p0 + 7j]；今夜所在的窗里还没送出过 → `acuteEscalation`，否则不推。
///    窗不随红夜滑动：清零后的持续病程每 3–4 天再红一次，实际是每周至多一条跟进。
/// 4. **幂等**：id = `"acute.<cycleID>"` 已送出过（临时 → 正式、修正）→ 不推。
/// 5. **抑制**（不推，但仍算进事件）：readiness 不含急性层；急性交给 WHOOP；设备不一致（急性主通道是睡眠 RHR，规格 4.4 / 12）；
///    收紧级 L > 0 时统计量要 ≥ (1 + 0.25 L) × 当夜阈值（阈值缺失 → 不推）。
/// 5′. **身体不适**（阶段 7 Task 15，裁定 R-P7-25）：今夜带 FEELING_UNWELL（用户标签覆盖的夜）不推；事件的第一个红夜带它（事件起于标签期内）
///    则整件不推（7 天链）。只看引擎输出的标签——标签是引擎运行时读到的，事后补标让重算的夜带上，之后的红夜照此判。
/// 6. **时刻**：当地 [07:00, 22:00) 内立即，否则顺延到下一个 07:00；立即送达且 app 在前台 → 横幅通道。
///
/// 日上限（≤ 1 条 / 当地日）不在这里：协调器在「推」之后再过 `AcuteNotificationGate`（按送达日计）。
public enum AcutePushPolicy {

    /// `.none(reason:)` 的理由（只进日志与测试）。
    public enum Reason {
        public static let notRed = "notRed"
        public static let alreadyDelivered = "alreadyDelivered"
        public static let notReady = "notReady"
        public static let deferredToWhoop = "deferredToWhoop"
        public static let deviceInconsistent = "deviceInconsistent"
        public static let thresholdMissing = "thresholdMissing"
        public static let tightened = "tightened"
        public static let escalationWindowUsed = "escalationWindowUsed"
        public static let userMarkedUnwell = "userMarkedUnwell"
    }

    /// - `tonight`：要决定的这一夜（最新结算的周期）。
    /// - `history`：此前的夜（顺序不限；与今夜同下标或更晚的忽略）。只有红夜参与事件分段；越阈的非红夜参与「连续 N 晚」。
    /// - `delivered`：已送出的通知（`notificationSent` 事件；周报与别的种类忽略）。
    public static func decide(
        tonight: AcuteNight, history: [AcuteNight], delivered: [NotificationRecord],
        guards: NotificationGuards, now: Date, calendar: Calendar
    ) -> AcutePushDecision {
        guard tonight.isRed else { return .none(reason: Reason.notRed) }
        let id = id(cycleID: tonight.cycleID)
        guard !delivered.contains(where: { $0.id == id }) else { return .none(reason: Reason.alreadyDelivered) }
        if let reason = suppression(tonight: tonight, guards: guards) {
            return .none(reason: reason)
        }

        let earlier = history.filter { $0.dayIndex < tonight.dayIndex }
        let pushedDays = delivered.filter(\.isAcute).compactMap(\.dayIndex).filter { $0 < tonight.dayIndex }
        let eventStart = eventStartDay(
            tonight: tonight.dayIndex, earlierRedDays: earlier.filter(\.isRed).map(\.dayIndex) + pushedDays
        )
        if isMarkedUnwell(tonight) || earlier.contains(where: { $0.dayIndex == eventStart && isMarkedUnwell($0) }) {
            return .none(reason: Reason.userMarkedUnwell)
        }
        let pushedInEvent = pushedDays.filter { $0 >= eventStart }.sorted()
        let kind: NotificationKind
        if let firstPush = pushedInEvent.first {
            let window = escalationWindow(firstPush: firstPush, tonight: tonight.dayIndex)
            guard !pushedInEvent.contains(where: { window.contains($0) }) else {
                return .none(reason: Reason.escalationWindowUsed)
            }
            kind = .acuteEscalation
        } else {
            kind = .acuteInitial
        }

        let deliverAt = deliveryTime(now: now, calendar: calendar)
        let channel: DeliveryChannel = deliverAt == now && guards.appInForeground ? .banner : .push
        let facts = NotificationFacts(
            layer: .acute, featureKey: FeatureKey.sleepRHR.rawValue, worsening: true,
            consecutiveNights: consecutiveNights(tonight: tonight, history: earlier), windowWeeks: nil,
            cause: cause(labels: tonight.labels), action: nil
        )
        return .deliver(NotificationRecord(
            id: id, kind: kind, cycleID: tonight.cycleID, dayIndex: tonight.dayIndex, deliverAt: deliverAt, channel: channel,
            facts: facts
        ))
    }

    /// 急性通知的 id（也是系统本地通知的 identifier）。
    public static func id(cycleID: String) -> String {
        AppCoreConstants.Notification.acuteIDPrefix + cycleID
    }

    /// 当地 [07:00, 22:00) 内立即；否则下一个 07:00（07:00 之前是当天的，22:00 起是次日的）。
    public static func deliveryTime(now: Date, calendar: Calendar) -> Date {
        let hour = calendar.component(.hour, from: now)
        if hour >= AppCoreConstants.Notification.acuteWindowStartHour && hour < AppCoreConstants.Notification.acuteWindowEndHour {
            return now
        }
        let opening = DateComponents(hour: AppCoreConstants.Notification.acuteWindowStartHour, minute: 0, second: 0)
        return calendar.nextDate(after: now, matching: opening, matchingPolicy: .nextTime) ?? now
    }

    // MARK: - 私有

    /// 抑制条件，按 readiness → 交给 WHOOP → 设备不一致 → 收紧的顺序给第一条理由；都不成立为 nil。
    private static func suppression(tonight: AcuteNight, guards: NotificationGuards) -> String? {
        guard guards.readiness.contains(.acute) else { return Reason.notReady }
        guard !guards.acuteDeferredToWhoop else { return Reason.deferredToWhoop }
        guard !guards.deviceInconsistent else { return Reason.deviceInconsistent }
        let level = guards.level(.acute)
        guard level > 0 else { return nil }
        guard let threshold = tonight.threshold else { return Reason.thresholdMissing }
        let factor = 1 + AppCoreConstants.Notification.Tightening.acuteThresholdStep * Double(level)
        return tonight.statistic >= factor * threshold ? nil : Reason.tightened
    }

    /// 这一夜带 FEELING_UNWELL（用户标签覆盖的夜，阶段 7 Task 15）。
    private static func isMarkedUnwell(_ night: AcuteNight) -> Bool {
        night.labels.contains(ContextLabel.feelingUnwell.rawValue)
    }

    /// 今夜所在事件的第一个红夜：从今夜往回，相邻红夜相隔 ≤ 7 天就连上。送出过的夜也算红夜——临时结算时红、正式结算时不红的那一夜
    /// 已经推过了，仍把事件连着，免得几天后的红夜再来一条首推。
    private static func eventStartDay(tonight: Int, earlierRedDays: [Int]) -> Int {
        let reds = Set(earlierRedDays).sorted(by: >)
        var start = tonight
        for day in reds {
            guard start - day <= AppCoreConstants.Notification.acuteEventWindowDays else { break }
            start = day
        }
        return start
    }

    /// 今夜所在的升级窗 W_j = (p0 + 7(j−1), p0 + 7j]，j = ⌈(今夜 − p0) / 7⌉（今夜 > p0）。
    private static func escalationWindow(firstPush: Int, tonight: Int) -> ClosedRange<Int> {
        let length = AppCoreConstants.Notification.acuteEventWindowDays
        let j = (tonight - firstPush + length - 1) / length
        return (firstPush + length * (j - 1) + 1)...(firstPush + length * j)
    }

    /// 「连续 N 晚」：从今夜往回逐夜（行下标相连）统计量越过当夜阈值的夜数；至少是确认所需的连续夜数（2）——
    /// 旧事件没有阈值、或前一夜不在历史里时按 2。缺失夜的统计量不变，也会被算进来（引擎输出里分不出，只影响文案里的数字）。
    private static func consecutiveNights(tonight: AcuteNight, history: [AcuteNight]) -> Int {
        let byDay = Dictionary(history.map { ($0.dayIndex, $0) }, uniquingKeysWith: { _, later in later })
        var count = 0
        var night: AcuteNight? = tonight
        while let current = night, let threshold = current.threshold, current.statistic > threshold {
            count += 1
            night = byDay[current.dayIndex - 1]
        }
        return max(count, EngineParameters.CUSUM.redConfirmationNights)
    }

    /// 当夜标签按 CLOCK_SHIFT > TRAINING > LATE > WEEKEND 取第一个；都没有 → 常见外因。
    private static func cause(labels: [String]) -> CauseHint {
        for label in AppCoreConstants.Notification.acuteCauseLabels where labels.contains(label.rawValue) {
            return .label(label.rawValue)
        }
        return .commonExternal
    }
}
