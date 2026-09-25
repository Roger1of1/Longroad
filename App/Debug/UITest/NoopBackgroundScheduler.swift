#if DEBUG
import AppCore
import Foundation

/// UI 测试的后台刷新提交（裁定 R-P6-17）：不提交真 BG 请求。
struct NoopBackgroundScheduler: BackgroundTaskScheduling {
    func submit(identifier: String, earliestBeginDate: Date) throws {}
}
#endif
