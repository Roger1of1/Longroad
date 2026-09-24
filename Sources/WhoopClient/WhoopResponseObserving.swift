import Foundation

/// 观察每一个 WHOOP 数据端点的响应（阶段 5 C 线）：组合根注入 Ingestion 的 `WhoopTrafficGovernor`，它据 `X-RateLimit-Remaining`
/// 在限额用尽时提前闭闸（下一个请求必然 429 时不再发），并把限流头记进诊断统计。同步调用、不得抛：观察不改变请求的结果。
public protocol WhoopResponseObserving: Sendable {
    /// `status`：HTTP 状态码；`rateLimit`：这个响应的限流头（没有就是全 nil）。
    func observe(status: Int, rateLimit: RateLimitHeaders)
}
