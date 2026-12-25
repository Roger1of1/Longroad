import AppCore
import Foundation

/// Apple 健康的读取授权与档案三项（阶段 6 第 7.1 节）。HealthKit 不告诉 app 读权限是否被拒，只能知道「请求过没有」。
@MainActor
public protocol HealthAccessPort: AnyObject {
    /// 最近一次读到的性别、生日、经期；nil = 还没读过。
    var healthFacts: HealthProfileFacts? { get }
    /// 读过档案、但缺性别或生日。
    var needsProfile: Bool { get }
    /// 健康 app 里有 WHOOP 写入的步数（引导的「关掉重复的步数」一步）。
    var hasWhoopStepWrites: Bool { get }
    /// 读权限是否已请求过；nil = 设备不支持健康数据。
    func healthAuthorizationRequested() async -> Bool?
    /// 申请读权限（一张授权页）并补齐依赖 HealthKit 的一半。
    func requestHealthAccess() async
    /// "Use my data" (D-UI-25): stores the choice, asks for Health and starts reading the history for the first picture; returns once
    /// Apple's sheet is answered. The only call that ends "Look around first" (`HealthConsent`).
    func startUsingHealth() async
    func reloadHealthFacts() async
}
