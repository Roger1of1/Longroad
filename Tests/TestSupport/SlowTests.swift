import Foundation
import Testing

/// 慢测试门控（阶段 4 收口）：默认 `swift test --no-parallel` 只跑快速套件，合并前 `DV_SLOW_TESTS=1 swift test --no-parallel` 跑全量。
///
/// 规则（README「测试」）：
/// - 被门控的是**规模本身就是目的**的测试：实验分析的置信序列蒙特卡洛（Experiment）、精神预报校准的多种子收敛（SceneEngine）、
///   回放实验室的冒烟与确定性、`UserReplay` 的多用户夹具（EngineReplayLab）。它们的断言在小规模上同样成立，只是规模大才有统计
///   功效或覆盖面。每个被门控的测试都有一个**不门控的缩小版**（同一断言、更少序列 / 种子 / 人 / 天），所以默认套件仍然会被同一类
///   回归打红；全量版只在合并前兜底。
/// - 引擎的长序列性质测试（「增量 = 全量」、设备阶跃等）不门控：它们慢只因为 debug 构建不优化，`Package.swift` 让 macOS 上的
///   debug 构建以 `-O` 编 ModelEngine 之后每条都在一两秒内（见那里的注释）。
/// - 门控一律经 `.slowGate` / `scale(quick:full:)`（这里写一处，各测试 target 引用），不在各处各自读环境变量。
public enum SlowTests {
    /// 打开全量模式的环境变量；值为 `1` 时跑被门控的完整规模测试。
    public static let environmentVariable = "DV_SLOW_TESTS"

    /// 全量模式是否打开。
    public static var isEnabled: Bool {
        ProcessInfo.processInfo.environment[environmentVariable] == "1"
    }

    /// 按模式取规模：默认 `quick`，全量模式 `full`。只给「整个 suite 共用一份夹具」的地方用（夹具的规模随模式变，断言不变）；
    /// 单个测试一律写成「缩小版 + `.slowGate` 的完整版」两条。
    public static func scale<Value>(quick: Value, full: Value) -> Value {
        isEnabled ? full : quick
    }
}

extension Trait where Self == ConditionTrait {
    /// 完整规模的慢测试：默认跳过，`DV_SLOW_TESTS=1` 时运行。同名的缩小版不带它、默认照跑。
    public static var slowGate: Self {
        .enabled(
            if: SlowTests.isEnabled,
            "完整规模的慢测试：设 \(SlowTests.environmentVariable)=1 才跑（合并前全量）；默认套件跑它的缩小版"
        )
    }
}
