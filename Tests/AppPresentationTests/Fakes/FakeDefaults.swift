import AppCore
import Foundation

/// 每个测试一份易失的 defaults 域（假端口里要 `SharedDefaults` 的地方用）。
enum FakeDefaults {
    static func make() throws -> SharedDefaults {
        guard let defaults = UserDefaults(suiteName: "AppPresentationTests.\(UUID().uuidString)") else {
            throw FakePortError.unscripted
        }
        return SharedDefaults(defaults)
    }
}
