import AppCore
import SwiftUI
import os

/// app 入口。本任务只有一个占位屏：目的是能装机、能跑实机清单（`docs/field-validation.md` 第 12–15 项）。
/// 满屏场景、手势、会话 UI 由 Task 15 填。
///
/// 阶段 3 Task 12：`init` 里注册 BGTask（BGTaskScheduler 要求在启动完成前注册；处理器经 `AppEnvironment.shared()` 拿组合根，
/// 后台唤醒时没有 UI 场景也能建）；`scenePhase == .active` 走触发 2。
@main
struct DualVitalsApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var environment: AppEnvironment?
    @State private var startupFailure: String?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app")

    init() {
        BackgroundTaskAdapter().register(identifier: AppCoreConstants.Background.taskIdentifier) {
            do {
                return try await AppEnvironment.shared().runBackgroundRefresh()
            } catch {
                Logger(subsystem: "com.thinkspace.dualvitals", category: "app")
                    .error("后台刷新时组合根启动失败：\(String(describing: error), privacy: .public)")
                return false
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let environment {
                    Text(environment.needsProfile ? "请在健康 app 设置生日与性别" : "DualVitals")
                } else if let startupFailure {
                    Text(startupFailure)
                } else {
                    ProgressView()
                }
            }
            .padding()
            .task {
                await start()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active, let environment else { return }
                Task { await environment.appBecameActive() }
            }
        }
    }

    /// 组合根只建一次；容器建不起来（App Group 缺失）显示原因而不是崩溃。建好后立刻走一次触发 2（首屏即时：
    /// 首次申请 HealthKit 读权限、补齐依赖 HealthKit 的一半、结算与刷新）。
    private func start() async {
        guard environment == nil, startupFailure == nil else { return }
        do {
            let built = try AppEnvironment.shared()
            environment = built
            await built.appBecameActive()
        } catch {
            logger.error("组合根启动失败：\(String(describing: error), privacy: .public)")
            startupFailure = "启动失败：\(String(describing: error))"
        }
    }
}
