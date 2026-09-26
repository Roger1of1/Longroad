import Foundation
import ModelEngine
import VitalsCore

/// V 表预注册网格的一格（阶段 7 Task 12，计划 Task 12「预注册选择」）：月经处理 + 生殖健康区间从哪来。
///
/// - `V0`（现行对照）：旧相位（取模、周期后半）、旋转 Fourier、分层窗 + LUTEAL 入 R0、锚点变化不续跑——ModelEngine 2.12.0 的月经处理。
/// - `M1…M4`（候选）：新相位（从预测下次往回数、超期变未知、宫内节育器规则对所有人）、锚定的回归 Fourier、锚点续跑，
///   × `MenstrualHandling` 四种；生殖区间**没读到**（Q2 未获批，R-P7-G1）——这是会进生产的样子，预注册的选择只在这四格里选。
/// - `Q1…Q4`（Q2 的假设，只报告、不参与选择，裁定 R-P7-M9）：同 M1…M4，但生殖区间按实验室真值读到（激素避孕的人每人一段口服避孕、
///   宫内节育器的人一段宫内节育器，都从头到尾）——「owner 批准读取、且用户都在健康 app 记了避孕方式」的上限。
public struct MenstrualVariant: Sendable, Hashable, Comparable {
    public enum StatusSource: String, Sendable, Hashable {
        /// 没读到生殖健康区间（Q2 未获批；现在的生产）。
        case notRead
        /// 按实验室真值读到（Q2 的假设）。
        case labTruth
    }

    public let id: String
    public let tuning: MenstrualTuning
    public let statusSource: StatusSource
    /// 在网格里的次序（平局规则的最后一级、表的行序）。
    public let order: Int

    public init(id: String, tuning: MenstrualTuning, statusSource: StatusSource, order: Int) {
        self.id = id
        self.tuning = tuning
        self.statusSource = statusSource
        self.order = order
    }

    public static func < (lhs: MenstrualVariant, rhs: MenstrualVariant) -> Bool { lhs.order < rhs.order }

    /// 现行对照（ModelEngine 2.12.0 的月经处理）。
    public static let control = MenstrualVariant(id: "V0", tuning: .legacy, statusSource: .notRead, order: 0)

    /// 预注册的四个候选（计划 Task 12：`MenstrualHandling` 四种，都在新相位与回归 Fourier 之上）。
    public static let candidates: [MenstrualVariant] = MenstrualHandling.allCases.enumerated().map { index, handling in
        MenstrualVariant(
            id: "M\(index + 1)", tuning: MenstrualTuning(phaseRule: .anchoredCycle, handling: handling), statusSource: .notRead,
            order: index + 1
        )
    }

    /// Q2 的假设（只报告）。
    public static let approvedWhatIf: [MenstrualVariant] = MenstrualHandling.allCases.enumerated().map { index, handling in
        MenstrualVariant(
            id: "Q\(index + 1)", tuning: MenstrualTuning(phaseRule: .anchoredCycle, handling: handling), statusSource: .labTruth,
            order: 10 + index + 1
        )
    }

    /// 离现行的改动数（平局规则，裁定 R-P7-M8）：分层 → 扣偏移算一处，LUTEAL 移出 R0 算一处（新相位、回归 Fourier、续跑四格共有，不计）。
    public var changeCount: Int {
        (tuning.handling.subtractsOffsets ? 1 : 0) + (tuning.handling.lutealInR0 ? 0 : 1)
    }

    public var title: String {
        switch (tuning.phaseRule, statusSource) {
        case (.legacyModulo, _): "现行（旧相位、旋转 Fourier、分层 + R0）"
        case (.anchoredCycle, .notRead): "新相位 · \(tuning.handling.rawValue)"
        case (.anchoredCycle, .labTruth): "新相位 · \(tuning.handling.rawValue) · 读到避孕（Q2 假设）"
        }
    }

    /// 这一格给某个用户的生殖健康区间。
    func reproductiveStatus(for user: SyntheticUser) -> ReproductiveStatusCoverage {
        switch statusSource {
        case .notRead:
            return .unavailable
        case .labTruth:
            let start = Date(timeIntervalSince1970: 0)
            switch user.traits.reproductive?.kind {
            case .hormonalContraception:
                return .available([ReproductiveStatusInterval(kind: .contraceptionOral, start: start, end: nil)])
            case .intrauterineCopper, .intrauterineHormonal:
                return .available([ReproductiveStatusInterval(kind: .contraceptionIntrauterine, start: start, end: nil)])
            case .natural, nil:
                return .available([])
            }
        }
    }
}
