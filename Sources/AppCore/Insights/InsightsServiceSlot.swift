import Foundation
import Synchronization

/// 此刻这一代的数据产品服务（阶段 7 Task 24）：周任务运行器只建一次，数据产品的服务随档案整代重建——组合根每建一代就把新服务放进来，
/// 只建一次的周任务（`WeeklyDigestJob`）从这里取。同步存取（组合根在主 actor 的同步重建里放、周任务在任意并发上下文里取）。
public final class InsightsServiceSlot: Sendable {
    private let service = Mutex<InsightsService?>(nil)

    public init() {}

    /// 此刻的服务；档案不全、引擎没建时 nil。
    public var current: InsightsService? {
        service.withLock { $0 }
    }

    /// 换成新一代的服务（nil = 这一代没有）。
    public func set(_ newService: InsightsService?) {
        service.withLock { $0 = newService }
    }
}
