import Foundation
import Observation

/// Apple 健康授权视图（`HealthAccessView`，引导与设置共用）的模型。
///
/// Task 1 只建壳（冻结的视图桩 `HealthAccessView(model:)` 要它；裁定 R-P6-25）：最终的 `init(port:)` 与持有的端口。
/// 请求状态与请求动作在 Task 5 补全，不改 init。
@Observable @MainActor
public final class HealthAccessModel {
    @ObservationIgnored let port: any HealthAccessPort

    public init(port: any HealthAccessPort) {
        self.port = port
    }
}
