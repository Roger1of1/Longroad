import FocusSession
import Foundation
import VitalsCore

/// app 屏专注中的那一条（规格 10.5 / 10.6）：此刻在哪一段、这一段的计时区间。计时只用形状画（`ProgressView(timerInterval:)`，
/// 不显示数字，规格 10.6「进度一律用形状」）。纯函数。
public struct SessionProgress: Sendable, Equatable {

    public enum Stage: String, Sendable, Equatable, CaseIterable {
        case reading
        case walking
        case exercising
    }

    public let stage: Stage
    /// 这一段的区间：读段 / 走动段 = 预排段；运动 = [开始, 兜底时刻]。
    public let interval: ClosedRange<Date>
    /// 读段倒计时（剩下的读书时间在缩短）；走动与运动正计时。
    public let countsDown: Bool

    public init(stage: Stage, interval: ClosedRange<Date>, countsDown: Bool) {
        self.stage = stage
        self.interval = interval
        self.countsDown = countsDown
    }

    /// 屏上的一个词（不是度量，规格 10.6 允许），按 `language`（阶段 5 copy-en）。
    public func title(_ language: CopyLanguage) -> String {
        Self.title(of: stage).text(language)
    }

    /// 三个词（目录测试核对两种语言齐全）。
    public static var catalog: [CopyEntry] {
        Stage.allCases.map { CopyEntry("sessionProgress.\($0.rawValue)", title(of: $0)) }
    }

    /// "Focusing", not "Reading", since 25 December 2026 (D-UI-25): the session is for whatever the person does sitting down.
    private static func title(of stage: Stage) -> LocalizedCopy {
        switch stage {
        case .reading: LocalizedCopy(en: "Focusing", zhHans: "专注中")
        case .walking: LocalizedCopy(en: "Walk break", zhHans: "起身走走")
        case .exercising: LocalizedCopy(en: "Exercising", zhHans: "在运动")
        }
    }

    /// 会话此刻的一段；已结束（含已过兜底而未落库）为 nil。
    public static func current(of state: FocusSessionState, at date: Date) -> SessionProgress? {
        switch FocusSessionMachine.phase(of: state, at: date) {
        case .reading(let segment, _):
            SessionProgress(stage: .reading, interval: segment.start...max(segment.start, segment.end), countsDown: true)
        case .walking(let segment, _):
            SessionProgress(stage: .walking, interval: segment.start...max(segment.start, segment.end), countsDown: false)
        case .exercising(let since):
            SessionProgress(stage: .exercising, interval: since...max(since, state.timeoutDate), countsDown: false)
        case .ended:
            nil
        }
    }
}
