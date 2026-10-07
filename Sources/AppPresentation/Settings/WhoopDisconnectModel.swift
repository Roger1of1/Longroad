import AppCore
import Foundation
import Observation

/// 设置 WHOOP 页的「Disconnect…」（阶段 6 Task 6；裁定 R-P5-B9、B10）：两种方式（保留历史 / 同时删除 WHOOP 数据）都撤销授权、
/// 删手机上的凭据，经组合根的数据删除服务（墓碑 + 先停流水线）。
///
/// 结果：成功 → `disconnected(方式)`；抛错 → `incomplete`（没删干净；墓碑留着，下次打开 app 接着删——视图如实这么说）。
/// 进行中再点不重复调用端口（确认框之后的第二次点按、两个选项连点）。确认框由视图管；模型只在确认之后被调用。
@Observable @MainActor
public final class WhoopDisconnectModel {

    public enum Result: Sendable, Equatable {
        case disconnected(WhoopDisconnectMode)
        case incomplete
    }

    public private(set) var result: Result?
    public private(set) var isWorking = false
    @ObservationIgnored private let port: any WhoopConnectionPort

    public init(port: any WhoopConnectionPort) {
        self.port = port
    }

    public func disconnect(_ mode: WhoopDisconnectMode) async {
        guard !isWorking else { return }
        isWorking = true
        result = nil
        defer { isWorking = false }
        do {
            try await port.disconnectWhoop(mode: mode)
            result = .disconnected(mode)
        } catch {
            result = .incomplete
        }
    }
}
