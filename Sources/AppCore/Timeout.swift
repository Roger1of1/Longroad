import Foundation

/// 超时包裹（规格 11.4 触发 4「任务内网络超时 20 秒」）：`operation` 在 `seconds` 内完成给结果，否则取消它并返回 nil。
/// 两个子任务竞争，先到者胜；输的一方被 `group.cancelAll()` 取消——被包裹的操作要能响应取消（网络请求会，纯计算不会）。
func withTimeout<T: Sendable>(
    seconds: TimeInterval, operation: @escaping @Sendable () async -> T
) async -> T? {
    await withTaskGroup(of: T?.self) { group in
        group.addTask { await operation() }
        group.addTask {
            try? await Task.sleep(for: .seconds(seconds))
            return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}
