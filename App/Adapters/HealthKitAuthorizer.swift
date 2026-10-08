import Foundation
import HealthKit
import HealthKitSource
import ModelEngine
import os
import VitalsCore

/// `HealthAuthorizing` 的生产实现：一张授权页申请全部读权限（`toShare: []`，只读）。阶段 6 Task 3 由
/// `AppEnvironment.requestHealthAuthorizationOnce` / `healthAuthorizationRequested` 原样搬出；阶段 7 Task 4 起读项表是
/// `HealthReadItem`（唯一来源，裁定 R-P7-G1）。已装机的用户升级后下一次前台申请时，系统只为新加的读项弹页。
struct HealthKitAuthorizer: HealthAuthorizing {
    /// nil = 设备不支持健康数据。
    let store: HKHealthStore?
    private let logger = Logger(subsystem: "com.longroad.app", category: "app-environment")

    init(store: HKHealthStore?) {
        self.store = store
    }

    /// 一张授权页申请的全部读权限：首启时性别未知，只申请对所有人的读项（`HealthReadAudience.everyone`）；夜间来源为 Apple Watch 时
    /// 加上 Apple 夜间读项（`HealthReadAudience.appleWatchNights`，阶段 7 车道 I Task 32）；女性档案加上生殖健康三类
    ///（`HealthReadAudience.femaleProfile`，阶段 7 Task 34）。
    static func readTypes(sex: Sex?, nightSource: NightSource) -> Set<HKObjectType> {
        HealthReadItem.objectTypes(for: sex, nightSource: nightSource)
    }

    func requestAuthorization(sex: Sex?, nightSource: NightSource) async {
        guard let store else { return }
        let types = Self.readTypes(sex: sex, nightSource: nightSource)
        do {
            try await store.requestAuthorization(toShare: [], read: types)
        } catch {
            logger.error("HealthKit 读权限申请失败：\(String(describing: error), privacy: .public)")
            // 血压提示事件（iOS 26.2 起第三方可申请读、只读不能写，与高心率事件同类；按原始标识符探测，2026-10-08）只在读的集合里——
            // 不许的类型 HealthKit 抛的是 Objective-C 异常（Swift 接不住），不崩靠的是只申请读。这里只兜以 Swift 错误失败的情形：
            // 去掉它再申请一次，别让它连累整张授权页。
            guard let hypertension = HealthKitQuerying.hypertensionEventType, types.contains(hypertension) else { return }
            do {
                try await store.requestAuthorization(toShare: [], read: types.subtracting([hypertension]))
            } catch {
                logger.error("去掉血压提示事件后 HealthKit 读权限申请仍失败：\(String(describing: error), privacy: .public)")
            }
        }
    }

    /// 设置里「允许访问」看的状态。只进身体年龄的血压两项（`HealthReadItem.bodyAgeOnlyTypes`）不算在内：iOS 26.5–26.5.1 的系统回归让血压
    /// 一直是「待申请」（授权页里根本不出现），提示事件万一被拒会让状态查询抛错——两者都不该让按钮一直挂着、或把设备显示成不支持。
    /// 升级后补弹授权页不靠这里（`requestHealthAuthorizationOnce` 每个进程第一次进前台都申请一次，系统只为没决定过的类型弹页）。
    func authorizationRequested(nightSource: NightSource) async -> Bool? {
        await requested(Self.readTypes(sex: nil, nightSource: nightSource).subtracting(HealthReadItem.bodyAgeOnlyTypes))
    }

    func additionsRequested(sex: Sex) async -> Bool? {
        let types = Set(HealthReadItem.additions(for: sex).map(\.objectType))
        guard !types.isEmpty else { return true }
        return await requested(types)
    }

    /// 这些读权限是否都已经请求过（`statusForAuthorizationRequest` 为 `.unnecessary`）。
    private func requested(_ types: Set<HKObjectType>) async -> Bool? {
        guard let store else { return nil }
        do {
            let status = try await store.statusForAuthorizationRequest(toShare: [], read: types)
            return status == .unnecessary
        } catch {
            logger.notice("查询 HealthKit 授权请求状态失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
