import AppCore
import Ingestion

/// 引擎未就绪时给 `BackgroundRefreshRunner` 用的空结算：只为把「末尾重新提交」的链保住。
struct IdleSettlement: SettlementPerforming {
    func settle(trigger: SettlementTrigger) async -> SettlementResult {
        .noData
    }
}
