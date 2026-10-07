import Foundation
import Observation
import os

/// 设置 › Data 的「Delete All Data」（阶段 6 Task 8；裁定 R-P5-B11、B12、R-P6-9）：不可逆，只有本人确认之后才调端口。
///
/// - `requestDelete()` 只进 `confirming`（视图据此弹出说明删什么、不删什么的确认页），**不调端口**。
/// - `cancel()` 回到请求之前的样子（`idle`，或上次没删完时仍是 `incomplete`——取消不让「没删完」的事实消失）。
/// - `confirm()` 只在 `confirming` 时调端口**一次**：`deleting` → 成功 `done`、抛错 `incomplete`（没删干净；组合根的墓碑留着，下次打开
///   app 接着删——视图如实这么说，不吞错误）。删除中再点确认、确认之前点确认都不调用。
/// - 成功之后回到引导由根路由按 `onboardingCompleted` 驱动（组合根删完把偏好重读成首启），模型不导航。
/// - 锁定时照常可用（R-P6-9）：模型不看权益。
@Observable @MainActor
public final class DeleteAllModel {

    public enum Phase: Sendable, Equatable {
        case idle
        /// 确认页开着，等本人确认或取消。
        case confirming
        /// 端口调用进行中。
        case deleting
        /// 删完了（根路由随即回到引导）。
        case done
        /// 没删干净（某一步抛错）；下次打开 app 会接着删，也可以再试一次。
        case incomplete
    }

    public private(set) var phase: Phase = .idle
    /// 进确认页之前的样子（取消时回到它）。
    @ObservationIgnored private var restingPhase: Phase = .idle
    @ObservationIgnored private let port: any DataRightsPort
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "data-rights")

    public init(port: any DataRightsPort) {
        self.port = port
    }

    /// 本人点了「Delete All Data」：进确认，不删任何东西。删除进行中点按无效。
    public func requestDelete() {
        switch phase {
        case .idle, .done, .incomplete:
            restingPhase = phase
            phase = .confirming
        case .confirming, .deleting:
            break
        }
    }

    /// 本人在确认页取消：回到进确认之前的样子。只在确认中有效（删除已开始就取消不了）。
    public func cancel() {
        guard phase == .confirming else { return }
        phase = restingPhase
    }

    /// 本人在确认页确认：调一次端口。不在确认中（没请求、已取消、删除中、已删完）什么也不做。
    public func confirm() async {
        guard phase == .confirming else { return }
        phase = .deleting
        do {
            try await port.deleteAllData()
            phase = .done
        } catch {
            logger.error("删除全部数据没做完（下次打开接着删）：\(String(describing: error), privacy: .public)")
            phase = .incomplete
        }
    }
}
