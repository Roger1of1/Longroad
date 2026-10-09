import Foundation
import VitalsCore

/// 一条生殖健康样本（阶段 7 Task 34，裁定 R-P7-I4）：健康 app「周期跟踪 → 因素」里记的避孕、妊娠、哺乳，查询层只带出类别、起止与原始值
///（`HKSample` 不保证 Sendable）。映射成 `ReproductiveStatusInterval` 是纯函数（`HealthKitSource.reproductiveIntervals(samples:upTo:)`），
/// 不依赖 HealthKit，Linux 上也能测。
public struct ReproductiveStatusSample: Sendable, Equatable {
    /// `contraceptive`、`pregnancy` 或 `lactation`；别的类别在映射里丢掉。
    public let category: HealthCategory
    public let start: Date
    public let end: Date
    /// `HKCategorySample.value`：避孕是 `HKCategoryValueContraceptive` 的原始值，妊娠与哺乳是 `HKCategoryValue.notApplicable`（0，不读）。
    public let value: Int

    public init(category: HealthCategory, start: Date, end: Date, value: Int) {
        self.category = category
        self.start = start
        self.end = end
        self.value = value
    }
}

/// `HKCategoryValueContraceptive` 的原始值（iOS 14.3 起），按枚举写死让映射不依赖 HealthKit；macOS 上的测试对照 HealthKit 的枚举核过
///（`ReproductiveStatusReadTests`）。
public enum ContraceptiveValue {
    public static let unspecified = 1
    public static let implant = 2
    public static let injection = 3
    public static let intrauterineDevice = 4
    public static let intravaginalRing = 5
    public static let oral = 6
    public static let patch = 7

    /// 原始值 → 区间种类。认不出的值（以后的新方式）按「没写方式」：R-P7-M3 的安全方向（按激素避孕不建周期）。
    public static func kind(rawValue: Int) -> ReproductiveStatusInterval.Kind {
        switch rawValue {
        case oral: .contraceptionOral
        case patch: .contraceptionPatch
        case intravaginalRing: .contraceptionRing
        case implant: .contraceptionImplant
        case injection: .contraceptionInjection
        case intrauterineDevice: .contraceptionIntrauterine
        default: .contraceptionUnspecified
        }
    }
}

extension HealthKitSource {

    /// 纯函数：生殖健康样本 → 区间，按（开始、种类）升序、去重。
    /// - 结束时刻不早于 `upTo`（查询的上界，就是「此刻」）的算进行中（`end == nil`）：进行中的因素在健康 app 里没有结束日，
    ///   HealthKit 给它一个将来的结束时刻；
    /// - 结束不晚于开始（零长样本）也算进行中：偏向门控是安全的方向（R-P7-M3——拿不准时不建周期、孕期不评估长期层）。
    ///   这两条是按文档推断的口径，实地核对见 `docs/field-validation.md` 第 20 节；
    /// - 重叠的区间原样保留（门控看「落在任一区间里」，`CycleModel`），同一段记两次只留一条；
    /// - 不是这三类的样本丢掉。
    public static func reproductiveIntervals(samples: [ReproductiveStatusSample], upTo: Date) -> [ReproductiveStatusInterval] {
        var intervals: Set<ReproductiveStatusInterval> = []
        for sample in samples {
            let kind: ReproductiveStatusInterval.Kind
            switch sample.category {
            case .contraceptive: kind = ContraceptiveValue.kind(rawValue: sample.value)
            case .pregnancy: kind = .pregnancy
            case .lactation: kind = .lactation
            case .sleepAnalysis: continue
            }
            let ongoing = sample.end >= upTo || sample.end <= sample.start
            intervals.insert(ReproductiveStatusInterval(kind: kind, start: sample.start, end: ongoing ? nil : sample.end))
        }
        // 同开始、同种类的按结束排（进行中的在后），顺序与 `Set` 的散列无关。
        return intervals.sorted { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            if lhs.kind != rhs.kind { return lhs.kind.rawValue < rhs.kind.rawValue }
            return (lhs.end ?? .distantFuture) < (rhs.end ?? .distantFuture)
        }
    }
}
