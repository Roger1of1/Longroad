import Foundation

/// 来源白名单。
///
/// 规格 4.5：`HKStatisticsQuery` 默认按 Apple 私有算法合并多来源重叠样本，
/// 且受用户在健康 app 里的数据源排序影响。不能依赖它剔除 WHOOP 的整批写入，
/// 必须显式带来源谓词。
///
/// # 分类（实地核对 1，2026-09-24）
///
/// 原先按 bundle id 判：`com.apple.Health` 为 iPhone、`com.apple.health.` 前缀为手表。真机上 iPhone 与手表自己记录的样本来源**都是**
/// `com.apple.health.<设备 UUID>`（`docs/field-validation.md` 第 5b 项的预判），iPhone 的步速因此被判成手表、而步速只收 iPhone——
/// 实地数据 88 / 88 天没有步速，年龄引擎的步速项对所有用户恒缺。现在分两步：
/// 1. **谁写的**（bundle id）：只有 `com.apple.health.` 前缀的来源是 Apple 设备自己记录的传感器数据。`com.apple.Health` 是健康 app
///    本身（用户手动添加）、`com.whoop.` 是 WHOOP、其余是第三方 app——这一步不看设备，所以第三方 app 在 iPhone 上用 `HKDevice.local()`
///    写入的样本（设备看起来就是这台 iPhone、`productType` 也是）照样判为 `.other`，进不了任何量。
/// 2. **哪台设备**（只对第 1 步的 Apple 设备来源）：`productType` 前缀 `Watch` / `iPhone` 优先，没有时看 `deviceModel`
///    （`Watch` / `iPhone`，Apple 的 `HKDevice.model` 写法）；都认不出（iPad、AirPods、Vision Pro，或探不到样本）→ `.otherAppleDevice`，不进任何量。
///    两个字段的确切取值待实机确认（第 5b 项）：DEBUG 构建的来源日志与诊断报告的「HealthKit sources」一节会列出来。
public enum SourceAllowlist {
    /// Apple 设备（iPhone、Apple Watch……）自己记录的样本的来源 bundle id 前缀：`com.apple.health.<设备 UUID>`。
    public static let appleDevicePrefix = "com.apple.health."
    /// 健康 app 本身（用户手动添加的数据）。
    public static let healthAppBundle = "com.apple.Health"
    public static let whoopBundle = "com.whoop.iphone"
    /// WHOOP 各 app 的 bundle id 前缀。
    public static let whoopPrefix = "com.whoop."
    /// `productType` 的前缀（`Watch7,5`、`iPhone17,1`）与 `HKDevice.model` 的取值。
    static let watchModel = "Watch"
    static let iPhoneModel = "iPhone"

    /// 是不是 Apple 设备自己记录的来源（`com.apple.health.<UUID>`）。查询层只对这类来源探设备。区分大小写：健康 app 的
    /// `com.apple.Health` 不算。
    public static func isAppleDeviceBundle(_ bundleIdentifier: String) -> Bool {
        bundleIdentifier.hasPrefix(appleDevicePrefix)
    }

    /// 见类型注释「分类」。
    public static func classify(_ source: SourceDescriptor) -> SourceCategory {
        let bundle = source.bundleIdentifier
        if bundle.hasPrefix(whoopPrefix) { return .whoop }
        if bundle == healthAppBundle { return .healthApp }
        guard isAppleDeviceBundle(bundle) else { return .other }
        return appleDevice(productType: source.productType, deviceModel: source.deviceModel)
    }

    /// Apple 设备来源的设备：`productType` 前缀优先，其次 `deviceModel`；都认不出为 `.otherAppleDevice`。
    static func appleDevice(productType: String?, deviceModel: String?) -> SourceCategory {
        if let productType {
            if productType.hasPrefix(watchModel) { return .appleWatch }
            if productType.hasPrefix(iPhoneModel) { return .iPhone }
        }
        switch deviceModel {
        case watchModel: return .appleWatch
        case iPhoneModel: return .iPhone
        default: return .otherAppleDevice
        }
    }

    /// 每个量的合法来源。依据规格 4.2 的来源表（阶段 7 Task 4 的三个新量按同一设备口径：手表）。
    ///
    /// 类别类型不在这里：月经记录（`menstrualFlow`）本来就是用户在健康 app 手记或经期 app 写入，**不过**白名单
    ///（`HealthQuerying.menstrualFlowDays`）；生殖健康三类（T34，`reproductiveStatusSamples`）同一处理。
    public static func isAllowed(_ category: SourceCategory, for quantity: HealthQuantity) -> Bool {
        switch quantity {
        case .stepCount:
            // 手表与手机都会写步数，HealthKit 自己会去重；WHOOP 的整批写入必须排除。
            return category == .appleWatch || category == .iPhone
        case .appleStandTime:
            // 规格 4.2 的来源表写「Apple Watch / iPhone」，但 iPhone 不产生站立时长（站立环只在手表上）；只收手表是同一口径里更严的读法。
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
            // 的代理，混进 WHOOP 的样本会让没戴手表的日子也显得佩戴充足。iPhone 自己不测心率
            //（耳机测的心率经 iPhone 写入，同样不算手表佩戴）。
            return category == .appleWatch
        case .walkingHeartRateAverage, .heartRateRecoveryOneMinute:
            // 阶段 7 Task 4：两者都由手表在走路 / 锻炼时算出；第三方 app 可写同名类型（口径不明），WHOOP 不写。锁死在手表。
            return category == .appleWatch
        case .pushCount:
            // 阶段 7 Task 4：轮椅推动只有手表在轮椅模式下计（iPhone 不计）；第三方 app 的写入不收。
            return category == .appleWatch
        case .heartRateVariabilitySDNN, .respiratoryRate, .appleSleepingWristTemperature, .activeEnergyBurned, .physicalEffort:
            // 阶段 7 车道 I：Apple 夜间来源只收手表自己记录的（全局约束「不混源」）；WHOOP 往健康写呼吸率与 SpO2，第三方可写 HRV。
            return category == .appleWatch
        case .oxygenSaturation:
            // 同上。美版 2025-08 起血氧由 iPhone 计算，来源可能记为 iPhone（实机第 38 项待核）：核实之前只收手表，宁缺勿混。
            return category == .appleWatch
        }
    }

    public static func filter(
        _ sources: [SourceDescriptor], for quantity: HealthQuantity
    ) -> [SourceDescriptor] {
        sources.filter { isAllowed(classify($0), for: quantity) }
    }

    /// 锻炼不是数量型，单列一个白名单：只要 Apple Watch 的记录。
    /// WHOOP 也向 Health 写 HKWorkout，同一次训练会出现两条；iPhone 上记录的锻炼（手机的健身 app）也不收（规格 4.2「锻炼记录：来源 Apple Watch」）。
    public static func workoutSources(_ sources: [SourceDescriptor]) -> [SourceDescriptor] {
        sources.filter { classify($0) == .appleWatch }
    }

    /// 日志与诊断报告里的来源写法：不出现设备 UUID，也不出现用户装了哪些第三方 app。
    /// Apple 设备来源 → `com.apple.health.<device>`；健康 app 与 WHOOP 照写（公开的 bundle id）；第三方 app → `(third-party app)`。
    public static func redactedBundle(_ bundleIdentifier: String) -> String {
        if isAppleDeviceBundle(bundleIdentifier) { return appleDevicePrefix + "<device>" }
        if bundleIdentifier == healthAppBundle || bundleIdentifier.hasPrefix(whoopPrefix) { return bundleIdentifier }
        return "(third-party app)"
    }
}
