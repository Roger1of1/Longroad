import Foundation

/// 当日的位置阶梯（规格 10.1「位置公式」）：把昨夜睡眠项与到此刻的步数项折算成微生命，供小人位置 u 与走动段位移复用。
///
/// 数值全部已含 k(age, sex)、保留比 r 与权重 w（由 `AgeEngine.MicrolifeLadderBuilder` 算好），本类型只做分段线性插值，
/// 不知道年龄、性别、寿命表。放在 VitalsCore 是因为 AgeEngine（产出）、SceneEngine（位置 u）、FocusSession（走动段）都要用，
/// 而 widget 进程不链接 AgeEngine（阶段 3 计划附录 B 第 2 条）。
///
/// - `stepKnots` 升序，画面版为 [0, 4000, 6000, 8000, 10000]（≥60 岁整体 −2000 且首点 0）；`microliveKnots` 与之等长。
/// - u = (ML − minimum) / (maximum − minimum)：k 是分子分母的公因子，u 与年龄性别无关（计划附录 B 第 3 条）。
///   阶梯仍带 k，因为 `stepMicrolives` 也被走动段位移（Task 9）与结算（Task 11）复用。
public struct MicrolifeLadder: Sendable, Equatable, Codable {
    /// ML_sleep(昨夜)：短睡为负，睡够为 0；昨夜未知按睡够 = 0。
    public let sleepMicrolives: Double
    /// ML_sleep(<6 h)：当日理论最低的睡眠项。
    public let sleepMinimum: Double
    /// 步数节点，升序。
    public let stepKnots: [Double]
    /// 各节点的步数项微生命，与 `stepKnots` 等长。
    public let microliveKnots: [Double]

    /// 节点数必须 ≥ 2、等长、`stepKnots` 严格升序且全部有限；否则是调用方编程错误（与 R-3-7「维度不匹配一律 precondition」同一原则）。
    public init(sleepMicrolives: Double, sleepMinimum: Double, stepKnots: [Double], microliveKnots: [Double]) {
        precondition(Self.isValid(stepKnots: stepKnots, microliveKnots: microliveKnots), "阶梯节点必须 ≥ 2、等长、步数严格升序且有限")
        precondition(sleepMicrolives.isFinite && sleepMinimum.isFinite, "睡眠项必须有限")
        self.sleepMicrolives = sleepMicrolives
        self.sleepMinimum = sleepMinimum
        self.stepKnots = stepKnots
        self.microliveKnots = microliveKnots
    }

    /// 步数项微生命：节点间分段线性，两端封顶（< 首点取首点值，> 末点取末点值）。非有限步数按 0 步。
    public func stepMicrolives(atSteps steps: Double) -> Double {
        let count = stepKnots.count
        guard steps.isFinite, steps > stepKnots[0] else { return microliveKnots[0] }
        guard steps < stepKnots[count - 1] else { return microliveKnots[count - 1] }
        var index = 0
        while index + 1 < count - 1, steps >= stepKnots[index + 1] {
            index += 1
        }
        let x0 = stepKnots[index], x1 = stepKnots[index + 1]
        let y0 = microliveKnots[index], y1 = microliveKnots[index + 1]
        let fraction = (steps - x0) / (x1 - x0)
        return y0 + (y1 - y0) * fraction
    }

    /// 当日理论最低：ML_sleep(<6 h) + ML_steps(首点)。
    public var minimum: Double { sleepMinimum + microliveKnots[0] }

    /// 当日理论最高：ML_sleep(睡够) = 0，加 ML_steps(末点)。
    public var maximum: Double { microliveKnots[microliveKnots.count - 1] }

    /// 步数封顶（末点步数），也是虚线投影的上限（规格 10.1）。
    public var stepCap: Double { stepKnots[stepKnots.count - 1] }

    // MARK: - Codable（解码时校验，坏 payload 抛错而不是崩溃）

    private enum CodingKeys: String, CodingKey {
        case sleepMicrolives, sleepMinimum, stepKnots, microliveKnots
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let sleepMicrolives = try container.decode(Double.self, forKey: .sleepMicrolives)
        let sleepMinimum = try container.decode(Double.self, forKey: .sleepMinimum)
        let stepKnots = try container.decode([Double].self, forKey: .stepKnots)
        let microliveKnots = try container.decode([Double].self, forKey: .microliveKnots)
        guard Self.isValid(stepKnots: stepKnots, microliveKnots: microliveKnots), sleepMicrolives.isFinite, sleepMinimum.isFinite else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: container.codingPath, debugDescription: "MicrolifeLadder 节点非法")
            )
        }
        self.init(sleepMicrolives: sleepMicrolives, sleepMinimum: sleepMinimum, stepKnots: stepKnots, microliveKnots: microliveKnots)
    }

    private static func isValid(stepKnots: [Double], microliveKnots: [Double]) -> Bool {
        guard stepKnots.count >= 2, stepKnots.count == microliveKnots.count else { return false }
        guard stepKnots.allSatisfy(\.isFinite), microliveKnots.allSatisfy(\.isFinite) else { return false }
        for index in 1..<stepKnots.count where stepKnots[index] <= stepKnots[index - 1] {
            return false
        }
        return true
    }
}
