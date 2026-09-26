import Foundation
import ModelEngine
import VitalsCore

/// 「有点不对劲」三级（计划 Task 21，裁定 R-P7-28、R-P7-E45）。纯函数、确定性；结算、按库重建与回放实验室调同一个函数。
///
/// - likely ⇔ [t − 6, t] 内有确认红、且那一夜没被撤销（与急性推送、动作引擎的急性激活同一件事）；
/// - possible ⇔ 非 likely 且（黄；或门挡下——按 `OffSignalSettings.gate` 每夜、只算起始夜或不算；或当夜 ≥ 2 个通道超出；或连续规则）——`givesPossible` 为 false 时不出；
/// - 其余 none。缺 z 的通道既不算超出也不算正常。
public enum OffSignalGrader {

    /// possible 成立的原因（按判定顺序取第一条；实验室 Y 表分来源用）。
    public enum Cause: String, Sendable, CaseIterable {
        case yellow
        case gateWithheld
        case twoChannels
        case consecutive
    }

    /// 一夜的判定。
    public struct Result: Sendable, Equatable {
        public let grade: OffSignalGrade
        /// 当夜超出的通道（按 `OffSignalChannel` 的声明顺序）。
        public let channels: [OffSignalChannel]
        /// 含今夜往回连续有通道超出的夜数（行下标连续）。
        public let consecutiveNights: Int
        /// possible 的原因；不是 possible 为 nil。
        public let cause: Cause?
    }

    /// 红事件期往回看几天（含当夜：[t − 6, t]）。
    public static let redPeriodDays = 7

    /// `history` = 之前的夜（顺序不限，可有空洞），`tonight` = 今夜。
    public static func grade(
        tonight: OffSignalNight, history: [OffSignalNight], settings: OffSignalSettings = .production
    ) -> Result {
        let byIndex = Dictionary(history.map { ($0.dayIndex, $0) }, uniquingKeysWith: { _, later in later })
        let channels = outChannels(tonight, threshold: settings.threshold)
        var consecutive = channels.isEmpty ? 0 : 1
        var index = tonight.dayIndex - 1
        while consecutive > 0, let night = byIndex[index], !outChannels(night, threshold: settings.threshold).isEmpty {
            consecutive += 1
            index -= 1
        }
        if isRedPeriod(tonight: tonight, history: byIndex) {
            return Result(grade: .likely, channels: channels, consecutiveNights: consecutive, cause: nil)
        }
        guard settings.givesPossible else {
            return Result(grade: .none, channels: channels, consecutiveNights: consecutive, cause: nil)
        }
        let cause: Cause?
        if tonight.acuteIsYellow {
            cause = .yellow
        } else if tonight.cusumGateWithheld && gateCounts(settings.gate, previous: byIndex[tonight.dayIndex - 1]) {
            cause = .gateWithheld
        } else if channels.count >= 2 {
            cause = .twoChannels
        } else if let previous = byIndex[tonight.dayIndex - 1],
                  continues(tonight: channels, previous: outChannels(previous, threshold: settings.threshold), rule: settings.consecutive) {
            cause = .consecutive
        } else {
            cause = nil
        }
        return Result(grade: cause == nil ? .none : .possible, channels: channels, consecutiveNights: consecutive, cause: cause)
    }

    /// [t − 6, t] 内有没被撤销的确认红。
    public static func isRedPeriod(tonight: OffSignalNight, history: [Int: OffSignalNight]) -> Bool {
        let window = (tonight.dayIndex - (redPeriodDays - 1))...tonight.dayIndex
        return ([tonight] + window.compactMap { history[$0] }).contains { night in
            window.contains(night.dayIndex) && night.cusumIsRed && !night.redRevoked
        }
    }

    /// 当夜超出的通道（按声明顺序）：睡眠 RHR、呼吸率、皮温（热夜不算）z ≥ θ，ln rMSSD z ≤ −θ。
    public static func outChannels(_ night: OffSignalNight, threshold: Double) -> [OffSignalChannel] {
        var channels: [OffSignalChannel] = []
        if let z = night.baselineZ[.sleepRHR], z >= threshold { channels.append(.restingHeartRateUp) }
        if let z = night.baselineZ[.respiratoryRate], z >= threshold { channels.append(.respiratoryRateUp) }
        if !night.isHotNight, let z = night.baselineZ[.skinTemp], z >= threshold { channels.append(.skinTemperatureUp) }
        if let z = night.baselineZ[.lnRMSSD], z <= -threshold { channels.append(.hrvDown) }
        return channels
    }

    /// 门扣住的这一夜算不算 possible（R-P7-E46）：每夜都算；只算起始夜（前一行没扣住或没有前一行）；不算。
    static func gateCounts(_ rule: OffSignalSettings.GateRule, previous: OffSignalNight?) -> Bool {
        switch rule {
        case .everyNight: true
        case .onsetOnly: !(previous?.cusumGateWithheld ?? false)
        case .ignored: false
        }
    }

    static func continues(tonight: [OffSignalChannel], previous: [OffSignalChannel], rule: OffSignalSettings.Consecutive) -> Bool {
        switch rule {
        case .sameChannel: !Set(tonight).isDisjoint(with: previous)
        case .anyChannel: !tonight.isEmpty && !previous.isEmpty
        }
    }

    /// 报告里的摘要：日常原因只在 ≥ possible 时列，都没有给通用句；`alignedWithAlert` 恒 true（likely 按定义就是红事件期）。
    /// none 且没有身体不适标记 = `OffSignalSummary.none`（安静的一天不带超出通道等说明）。
    public static func summary(_ result: Result, reasons: [EverydayReason], userMarkedUnwell: Bool) -> OffSignalSummary {
        if result.grade == .none && !userMarkedUnwell { return .none }
        let listed = result.grade == .none ? [] : reasons
        return OffSignalSummary(
            grade: result.grade, channelsOutOfRange: result.channels, consecutiveNights: result.consecutiveNights,
            everydayReasons: listed, showsGenericReasons: result.grade != .none && listed.isEmpty,
            userMarkedUnwell: userMarkedUnwell, alignedWithAlert: true
        )
    }
}
