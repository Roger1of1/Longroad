import Foundation
import VitalsCore

/// 设置页改过的走动节奏（规格 10.5 节奏表「可在设置页改」）：按今晨状态档四格，没改的格为 nil、用 `Rhythm.standard(for:)`。
///
/// 存四个具名字段而不是 `[StatusTier: Rhythm]`：枚举键的字典在 JSON 里编成扁平数组，读起来与手改都别扭；四格是固定的。
/// 阶段 4 实验（规格 9.2）：本人覆盖了今晨那一档时，那场不随机化、用覆盖值（`ExperimentPlanner.skipReason` 的 `userOverride`，
/// 用户亲手定的节奏优先）；没覆盖的档由实验计划给每对节奏（`FocusSessionMachine.start(rhythms:)` 那一层，本类型不知道）。
/// 实验结论回写成个人节奏默认值（阶段 4 Task 10 `Experiment.PersonalRhythm.resolve`）**不写进**这里：这里只存用户亲手改的，
/// 「用户改的」与「实验得出的」因此始终分得开，解析时用户覆盖优先。
///
/// 住在 FocusSession 而不是 AppCore（阶段 4 Task 10 从 AppCore 移来）：`PersonalRhythm.resolve(tier:userOverrides:modes:)`
/// 在 `Experiment` 包里，而 `Experiment` 只依赖 {Foundation, VitalsCore, FocusSession}。它是节奏表的覆盖，与 `Rhythm` 同层；
/// 编码不变（AppPreferences 里存的 JSON 逐字节相同）。
public struct RhythmOverrides: Sendable, Equatable, Codable, Hashable {
    public var go: Rhythm?
    public var steady: Rhythm?
    public var care: Rhythm?
    public var recover: Rhythm?

    public init(go: Rhythm? = nil, steady: Rhythm? = nil, care: Rhythm? = nil, recover: Rhythm? = nil) {
        self.go = go
        self.steady = steady
        self.care = care
        self.recover = recover
    }

    /// 某一格的覆盖；nil 档（状态档缺失）按 Steady，与 `Rhythm.standard(for:)` 同一规则。
    public subscript(tier: StatusTier?) -> Rhythm? {
        get {
            switch tier {
            case .go: go
            case .steady, nil: steady
            case .care: care
            case .recover: recover
            }
        }
        set {
            switch tier {
            case .go: go = newValue
            case .steady, nil: steady = newValue
            case .care: care = newValue
            case .recover: recover = newValue
            }
        }
    }

    /// 实际用的节奏：覆盖优先，否则规格默认表。
    public func rhythm(for tier: StatusTier?) -> Rhythm {
        self[tier] ?? Rhythm.standard(for: tier)
    }

    public var isEmpty: Bool {
        go == nil && steady == nil && care == nil && recover == nil
    }
}
