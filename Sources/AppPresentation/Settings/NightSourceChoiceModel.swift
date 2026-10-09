import Foundation
import Ingestion
import Observation
import VitalsCore

/// 设置 Connections 最上面一行「Night Data」（阶段 6 附录 C 裁定 R-P6-35；车道 I T32 缺口 ①）：WHOOP / Apple Watch 两选一。
///
/// - 当前值取组合根**生效**的来源（`WhoopConnectionPort.nightSource`），不取档案设置里存的选择：没选过时它按 WHOOP 是否连接、
///   库里最新的周期推断（R-P7-I10），显示的应当是实际在用的那个。
/// - 选另一个先进确认（`pendingChoice`，视图据此弹 `confirmationDialog`：换来源等于换设备——从下一夜起按新来源、基线重建要几周、
///   之前的数据保留不混用）；确认之前不写设置。选当前值什么也不做（不弹确认）。
/// - 确认写 `ProfileSettings.nightSource`（`SettingsPort.updateProfileSettings`，只改这一项）；之后组合根自己重算来源、记换来源、
///   重建、需要时补申请 Apple 的夜间读项（`AppEnvironment.applyNightSourceChoice`）。
///
/// 确认按钮把对话框呈现的那个选择原样传回 `confirm(_:)`：对话框收起时系统可能先把 `isPresented` 置假（视图据此 `cancel()`）
/// 再跑按钮动作，确认不能依赖 `pendingChoice` 还在。
@Observable @MainActor
public final class NightSourceChoiceModel {

    /// 等待确认的选择；nil = 没有对话框。
    public private(set) var pendingChoice: NightSource?
    @ObservationIgnored private let whoop: any WhoopConnectionPort
    @ObservationIgnored private let settings: any SettingsPort

    public init(whoop: any WhoopConnectionPort, settings: any SettingsPort) {
        self.whoop = whoop
        self.settings = settings
    }

    /// 生效的夜间来源（组合根现算）。
    public var current: NightSource {
        whoop.nightSource
    }

    public var isConfirming: Bool {
        pendingChoice != nil
    }

    /// 本人在选择器里点了一个来源：与生效的相同 → 不弹确认、不写；不同 → 等确认。
    public func choose(_ source: NightSource) {
        pendingChoice = source == current ? nil : source
    }

    /// 本人在确认框里确认换成 `source`：只改 `nightSource` 一项写回；与生效的相同（期间已经换过去了）就不写。
    public func confirm(_ source: NightSource) {
        pendingChoice = nil
        guard source != current else { return }
        var updated = settings.profileSettings
        updated.nightSource = source
        guard updated != settings.profileSettings else { return }
        settings.updateProfileSettings(updated)
    }

    /// 取消（或对话框被收起）：不写。
    public func cancel() {
        pendingChoice = nil
    }
}
