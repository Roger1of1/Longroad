import Foundation
import ModelEngine
import VitalsCore

/// 「有点不对劲」的一夜（计划 Task 21）：从 `DailyEngineOutput` 映射的中立输入，只读急性层的输出。
public struct OffSignalNight: Sendable, Equatable {
    /// 引擎行下标（连续规则看 t − 1、红事件期看 [t − 6, t]）。
    public let dayIndex: Int
    /// 滞后稳健基线的 z（缺基线或缺观测的通道不在字典里）。
    public let baselineZ: [AcuteChannel: Double]
    public let acuteIsYellow: Bool
    public let cusumIsRed: Bool
    /// 确认成立但次要通道门没开（规格 7.1）。
    public let cusumGateWithheld: Bool
    /// 当夜急性判定是 R4 热夜：皮温的超出不算。
    public let isHotNight: Bool
    public let labels: Set<ContextLabel>
    /// 这一夜的红此刻已被 R3 改标 TRANSIENT_IMMUNE（撤销）。
    public let redRevoked: Bool

    public init(
        dayIndex: Int, baselineZ: [AcuteChannel: Double], acuteIsYellow: Bool, cusumIsRed: Bool, cusumGateWithheld: Bool,
        isHotNight: Bool, labels: Set<ContextLabel>, redRevoked: Bool
    ) {
        self.dayIndex = dayIndex
        self.baselineZ = baselineZ
        self.acuteIsYellow = acuteIsYellow
        self.cusumIsRed = cusumIsRed
        self.cusumGateWithheld = cusumGateWithheld
        self.isHotNight = isHotNight
        self.labels = labels
        self.redRevoked = redRevoked
    }

    /// 从引擎输出映射；`revised` = 此刻被 R3 改标 TRANSIENT_IMMUNE 的行下标（引擎的事后改标，`EngineService.currentRelabels()`）。
    public init(output: DailyEngineOutput, revised: Set<Int>) {
        self.init(
            dayIndex: output.dayIndex, baselineZ: output.baselineZ, acuteIsYellow: output.acuteIsYellow, cusumIsRed: output.cusumIsRed,
            cusumGateWithheld: output.cusumGateWithheld, isHotNight: output.acute == .hotNight, labels: output.labels,
            redRevoked: revised.contains(output.dayIndex)
        )
    }
}

/// 「有点不对劲」的判定设置（Y 表的一格；裁定 R-P7-E45）。
public struct OffSignalSettings: Sendable, Hashable, Comparable {
    /// 连续规则。
    public enum Consecutive: String, Sendable, Hashable, CaseIterable {
        /// 同一通道今夜与前一行都超出。
        case sameChannel
        /// 今夜与前一行各有 ≥ 1 个通道超出。
        case anyChannel
    }

    /// 「超出」的阈 θ（z 的绝对值）。
    public let threshold: Double
    public let consecutive: Consecutive
    /// false = 只给 likely（红事件期），possible 恒不出（Y 表选格之前、或不采纳时的生产）。
    public let givesPossible: Bool

    public init(threshold: Double, consecutive: Consecutive, givesPossible: Bool = true) {
        self.threshold = threshold
        self.consecutive = consecutive
        self.givesPossible = givesPossible
    }

    /// 预注册的六格（θ ∈ {2.0, 2.25, 2.5} × {同一通道, 任意通道}），按 θ 升序、同 θ 时「同一通道」在前（表的行序；严格次序见 `<`）。
    public static let grid: [OffSignalSettings] = [2.0, 2.25, 2.5].flatMap { threshold in
        Consecutive.allCases.map { OffSignalSettings(threshold: threshold, consecutive: $0) }
    }

    /// 生产：Y 表选格之前只给 likely（裁定 R-P7-E45「不采纳时」的口径）；超出通道照 θ = 2.0 列出（只作说明）。
    public static let production = OffSignalSettings(threshold: 2.0, consecutive: .sameChannel, givesPossible: false)

    public var label: String {
        guard givesPossible else { return "只给 likely" }
        return "θ " + String(format: "%.2f", threshold) + " · " + (consecutive == .sameChannel ? "同一通道" : "任意通道")
    }

    /// 严格程度的次序：θ 小的在前，同 θ 时「任意通道」（更松）在前——平局取更严的 = 取最大的。
    public static func < (lhs: OffSignalSettings, rhs: OffSignalSettings) -> Bool {
        if lhs.threshold != rhs.threshold { return lhs.threshold < rhs.threshold }
        return lhs.consecutive == .anyChannel && rhs.consecutive == .sameChannel
    }
}

/// 「有点不对劲」三级（计划 Task 21，裁定 R-P7-28、R-P7-E45）。纯函数、确定性；结算、按库重建与回放实验室调同一个函数。
///
/// - likely ⇔ [t − 6, t] 内有确认红、且那一夜没被撤销（与急性推送、动作引擎的急性激活同一件事）；
/// - possible ⇔ 非 likely 且（黄；或门挡下；或当夜 ≥ 2 个通道超出；或连续规则）——`givesPossible` 为 false 时不出；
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
        } else if tonight.cusumGateWithheld {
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

/// 「有点不对劲」时列出的日常原因（计划 Task 21）：只列测到或记下的，按 `EverydayReason` 的声明顺序。纯函数。
public enum EverydayReasonFinder {

    /// 晚锻炼：锻炼结束到入睡不到这么久。
    public static let lateWorkoutWindow: TimeInterval = 3 * 3_600

    /// - `labels`：当夜有效标签（TRAVEL、LATE、TRAINING、LUTEAL；高原与夏令时等 T15）；
    /// - `isHotNight`：当夜急性判定为 R4 热夜；
    /// - `lateWorkout`：锻炼结束到当夜入睡 < 3 小时（`isLateWorkout`）；
    /// - `loggedAlcohol`：导入的 journal 答了饮酒「是」。
    public static func reasons(labels: Set<ContextLabel>, isHotNight: Bool, lateWorkout: Bool, loggedAlcohol: Bool) -> [EverydayReason] {
        var found: Set<EverydayReason> = []
        if labels.contains(.travel) { found.insert(.travel) }
        if lateWorkout { found.insert(.lateWorkout) }
        if labels.contains(.training) { found.insert(.hardTrainingDay) }
        if isHotNight { found.insert(.warmNight) }
        if labels.contains(.late) { found.insert(.lateBedtime) }
        if loggedAlcohol { found.insert(.loggedAlcohol) }
        if labels.contains(.luteal) { found.insert(.lutealPhase) }
        return EverydayReason.allCases.filter(found.contains)
    }

    /// 有一次锻炼在入睡之前 3 小时内结束（结束不晚于入睡）。没有入睡时刻为 false。
    public static func isLateWorkout(workoutEnds: [Date], sleepOnset: Date?) -> Bool {
        guard let onset = sleepOnset else { return false }
        return workoutEnds.contains { $0 <= onset && onset.timeIntervalSince($0) < lateWorkoutWindow }
    }
}
