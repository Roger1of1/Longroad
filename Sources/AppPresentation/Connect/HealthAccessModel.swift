import Foundation
import Observation

/// Apple 健康授权（`HealthAccessPanel`；引导的健康一步与设置的 Apple Health 页共用）的模型（阶段 6 Task 5）。
///
/// HealthKit 不告诉 app 读权限被准还是被拒，只能知道「请求过没有」（`requested`）；nil = 设备不支持健康数据。「Allow access」→
/// `requestHealthAccess()`（一张授权页 + 补齐依赖 HealthKit 的一半），之后重读请求状态。请求进行中重复点按不再调用端口。
@Observable @MainActor
public final class HealthAccessModel {

    /// 读权限请求过没有；nil = 设备不支持。读到之前（`hasLoaded` 为假）按「还没请求」。
    public private(set) var requested: Bool? = false
    /// 已经从端口读过一次请求状态（视图读到之前不画按钮，免得已请求过的人看到一闪而过的「Allow access」）。
    public private(set) var hasLoaded = false
    public private(set) var isRequesting = false

    @ObservationIgnored let port: any HealthAccessPort

    public init(port: any HealthAccessPort) {
        self.port = port
    }

    /// 设备支持健康数据（读到之前按支持）。
    public var isSupported: Bool {
        requested != nil
    }

    /// 「Allow access」按钮：读过状态、设备支持、还没请求过。
    public var offersRequest: Bool {
        hasLoaded && requested == false
    }

    /// 读请求状态（视图出现时）。
    public func load() async {
        requested = await port.healthAuthorizationRequested()
        hasLoaded = true
    }

    /// 申请读权限，之后重读请求状态。设备不支持时什么也不做。
    public func request() async {
        guard !isRequesting, requested != nil else { return }
        await ask { await port.requestHealthAccess() }
    }

    /// "Use my data" (D-UI-25): the request with everything that follows from it (`HealthAccessPort.startUsingHealth()`). It goes through
    /// also where Health was asked for before (iOS then shows no sheet) and on a device without Health: the choice counts, and the sample
    /// day's status line says what is missing. A second tap while Apple's sheet is up does nothing.
    public func startUsing() async {
        guard !isRequesting else { return }
        await ask { await port.startUsingHealth() }
    }

    private func ask(_ request: () async -> Void) async {
        isRequesting = true
        defer { isRequesting = false }
        await request()
        requested = await port.healthAuthorizationRequested()
        hasLoaded = true
    }
}
