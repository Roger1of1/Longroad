import Foundation
import Storage
import VitalsCore
@testable import Ingestion

extension EngineFixtures {
    /// 手工放一份引擎快照的测试（模拟旧版本、别的档案）要连同「上次运行用的假日表」一起放：没有这一行时 `EngineService` 按假日表
    /// 变了全量重放（阶段 4 收口 R4-C-1，`EngineReplayReason.holidayTableChanged`）。缺省 = 服务缺省注入的只判星期。
    static func recordHolidayTable(_ holidays: HolidayCalendar = .weekdayOnly, in store: VitalsStore) async throws {
        try await store.saveState(
            featureKey: EngineService.holidayTableFeatureKey,
            payload: try JSONEncoder().encode(HolidayTableIdentity(holidays)),
            engineVersion: EngineService.holidayTableLayoutVersion, at: .distantPast
        )
    }
}
