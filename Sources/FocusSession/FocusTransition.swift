import Foundation

/// 一次归约的结果：新状态（nil = 空闲）与要执行的副作用列表（顺序即执行顺序）。
public struct FocusTransition: Sendable, Equatable, Codable, Hashable {
    public let state: FocusSessionState?
    public let effects: [FocusEffect]

    public init(state: FocusSessionState?, effects: [FocusEffect]) {
        self.state = state
        self.effects = effects
    }
}
