import Foundation

/// 假端口的错误：没编排结果的调用抛 `unscripted`（测试忘了编排会红，不会静默拿到一个假值）；编排的失败用 `scripted`。
enum FakePortError: Error, Equatable {
    case unscripted
    case scripted
}
