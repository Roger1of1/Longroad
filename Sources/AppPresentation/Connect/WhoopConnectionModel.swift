import AppCore
import Foundation
import Observation

/// WHOOP 连接视图（`WhoopConnectView`，引导与设置共用）的模型。
///
/// Task 1 只建壳（冻结的视图桩 `WhoopConnectView(model:)` 要它；裁定 R-P6-25）：最终的 `init(port:)` 与持有的端口。
/// 凭据表单、连接结果映射（`WhoopConnectOutcome`）与状态在 Task 5 补全，不改 init。
@Observable @MainActor
public final class WhoopConnectionModel {
    @ObservationIgnored let port: any WhoopConnectionPort

    public init(port: any WhoopConnectionPort) {
        self.port = port
    }
}
