import Foundation

/// 自我实验排程的一块：这几天做不做这个行为（带种子的随机块，提前显示接下来的条件）。
public struct ExperimentBlock: Sendable, Equatable, Codable {
    public let days: ClosedRange<LocalDay>
    public let withBehavior: Bool

    public init(days: ClosedRange<LocalDay>, withBehavior: Bool) {
        self.days = days
        self.withBehavior = withBehavior
    }
}
