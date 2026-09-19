import Foundation

/// `ActivityKitPresenter.start` 的失败原因。
enum ActivityKitPresenterError: Error, Sendable, Equatable {
    /// 用户在设置里关闭了本 app 的 Live Activity。
    case disabled
}
