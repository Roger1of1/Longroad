import Foundation

/// 组合根里依赖 HealthKit 的那一半启动（读档案 → 建引擎等 → 刷来源缓存 → 注册观察者）的可重入闸门。
///
/// BGAppRefresh 可能在锁屏时冷启动进程：HealthKit 加密不可读，性别 / 生日、来源缓存都读不到。若把「读不到」一次性定成「档案缺失」，
/// 进程被挂起保留后，用户解锁打开 app 拿到的是同一个实例——屏上仍是「请设置生日与性别」、组件不再更新，直到进程被回收。所以：
/// - 受保护数据不可读（锁屏）时不跑 `prepare`、返回 false；
/// - `prepare` 返回 false（读到一半撞上锁屏、来源缓存没刷上）不记为就绪，下一个触发（解锁、回前台、下一次后台刷新）再试；
/// - 全部成功才记为就绪，此后直接返回 true；并发调用合并成一次 `prepare`（前台与后台任务可能同时进来）。
///
/// 放在 AppCore 是为了能单测这套重入规则；`prepare` 本身（HealthKit 与组合根的装配）留在 app target。
@MainActor
public final class HealthReadinessGate {
    /// 已就绪（`prepare` 成功过一次）。
    public private(set) var isReady = false
    private var inFlight: Task<Bool, Never>?
    private let isProtectedDataAvailable: @MainActor () -> Bool

    /// - `isProtectedDataAvailable`：设备是否已解锁（生产传 `UIApplication.shared.isProtectedDataAvailable`）。
    public init(isProtectedDataAvailable: @escaping @MainActor () -> Bool) {
        self.isProtectedDataAvailable = isProtectedDataAvailable
    }

    /// 确保就绪；返回此刻是否就绪。
    @discardableResult
    public func ensureReady(_ prepare: @escaping @MainActor () async -> Bool) async -> Bool {
        if isReady { return true }
        if let inFlight { return await inFlight.value }
        guard isProtectedDataAvailable() else { return false }
        let task = Task { await prepare() }
        inFlight = task
        let ready = await task.value
        inFlight = nil
        if ready { isReady = true }
        return ready
    }
}
