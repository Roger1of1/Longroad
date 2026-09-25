import Synchronization

/// 插桩：记录进出，数同时在里面的个数与峰值；另记「不同种类的同时在里面」（导入与结算交错——同一代的结算之间并发是允许的）。
final class OverlapProbe: Sendable {
    private struct State {
        var inside: [String: Int] = [:]
        var peak = 0
        var mixed = false
        var entries: [String] = []
    }

    private let state = Mutex(State())

    func enter(_ label: String) {
        state.withLock {
            if $0.inside.contains(where: { $0.key != label && $0.value > 0 }) {
                $0.mixed = true
            }
            $0.inside[label, default: 0] += 1
            $0.peak = max($0.peak, $0.inside.values.reduce(0, +))
            $0.entries.append("+" + label)
        }
    }

    func exit(_ label: String) {
        state.withLock {
            $0.inside[label, default: 0] -= 1
            $0.entries.append("-" + label)
        }
    }

    /// 此刻在里面的个数（各种类合计）。
    var inside: Int { state.withLock { $0.inside.values.reduce(0, +) } }
    var peak: Int { state.withLock { $0.peak } }
    /// 曾有两种不同的在里面同时出现。
    var mixed: Bool { state.withLock { $0.mixed } }
    var entries: [String] { state.withLock { $0.entries } }
}
