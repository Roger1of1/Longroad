import SwiftUI
import os

/// app 入口。本任务只有一个占位屏：目的是能装机、能跑实机清单（`docs/field-validation.md` 第 12–15 项）。
/// 满屏场景、手势、会话 UI 由 Task 15 填。
@main
struct DualVitalsApp: App {
    @State private var environment: AppEnvironment?
    @State private var startupFailure: String?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app")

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
        }
    }

    /// 组合根只建一次；容器建不起来（App Group 缺失）显示原因而不是崩溃。
    private func start() async {
        guard environment == nil, startupFailure == nil else { return }
        do {
            let built = try AppEnvironment.production()
            environment = built
            await built.bootstrap()
        } catch {
            logger.error("组合根启动失败：\(String(describing: error), privacy: .public)")
            startupFailure = "启动失败：\(String(describing: error))"
        }
    }
}
