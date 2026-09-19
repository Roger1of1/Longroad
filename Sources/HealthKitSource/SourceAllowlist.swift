import Foundation

/// 我们关心的 HealthKit 数量类型。
public enum HealthQuantity: String, Sendable, CaseIterable {
    case stepCount
    case appleStandTime
    case walkingSpeed
    case vo2Max
    case restingHeartRate
    /// 白天心率。阶段 2 只用它「有样本的 5 分钟桶数」做佩戴时长代理（规格 4.4 / 4.5、R-16-1），
    /// 不用它的数值。
    case heartRate
}

/// 一个 HealthKit 数据来源。
public struct SourceDescriptor: Sendable, Hashable {
    public let bundleIdentifier: String
    public let name: String

    public init(bundleIdentifier: String, name: String) {
        self.bundleIdentifier = bundleIdentifier
        self.name = name
    }
}

public enum SourceCategory: Sendable, Hashable {
    case appleWatch
    case iPhone
    case whoop
    case other
}

/// 来源白名单。
///
/// 规格 4.5：`HKStatisticsQuery` 默认按 Apple 私有算法合并多来源重叠样本，
/// 且受用户在健康 app 里的数据源排序影响。不能依赖它剔除 WHOOP 的整批写入，
/// 必须显式带来源谓词。
public enum SourceAllowlist {
    public static let appleWatchPrefix = "com.apple.health."
    public static let iPhoneBundle = "com.apple.Health"
    public static let whoopBundle = "com.whoop.iphone"

    public static func classify(_ bundleIdentifier: String) -> SourceCategory {
        if bundleIdentifier == iPhoneBundle { return .iPhone }
        if bundleIdentifier.hasPrefix(appleWatchPrefix) { return .appleWatch }
        if bundleIdentifier.hasPrefix("com.whoop.") { return .whoop }
        return .other
    }

    /// 每个量的合法来源。依据规格 4.2 的来源表。
    public static func isAllowed(_ category: SourceCategory, for quantity: HealthQuantity) -> Bool {
        switch quantity {
        case .stepCount:
            // 手表与手机都会写步数，HealthKit 自己会去重；WHOOP 的整批写入必须排除。
            return category == .appleWatch || category == .iPhone
        case .appleStandTime:
            return category == .appleWatch
        case .walkingSpeed:
            // 步速由 iPhone 在腰部口袋时产生，不是手表数据。
            return category == .iPhone
        case .vo2Max:
            // 该类型第三方可写，必须锁死在手表。
            return category == .appleWatch
        case .restingHeartRate:
            // WHOOP 每天写一条睡眠期 RHR，与 Apple 的清醒期 RHR 不是同一个生理量。
            return category == .appleWatch
        case .heartRate:
            // 规格 4.5：WHOOP 往 Health 写锻炼与睡眠时段的心率。桶数是「手表戴了多久」
            // 的代理，混进 WHOOP 的样本会让没戴手表的日子也显得佩戴充足。iPhone 不产生心率。
            return category == .appleWatch
        }
    }

    public static func filter(
        _ sources: [SourceDescriptor], for quantity: HealthQuantity
    ) -> [SourceDescriptor] {
        sources.filter { isAllowed(classify($0.bundleIdentifier), for: quantity) }
    }

    /// 锻炼不是数量型，单列一个白名单：只要 Apple Watch 的记录。
    /// WHOOP 也向 Health 写 HKWorkout，同一次训练会出现两条。
    public static func workoutSources(_ sources: [SourceDescriptor]) -> [SourceDescriptor] {
        sources.filter { classify($0.bundleIdentifier) == .appleWatch }
    }
}
