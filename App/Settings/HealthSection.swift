import AppCore
import SwiftUI

/// Apple 健康（规格 10.6「设置页」、10.7 第二步、4.4 WHOOP 步数写入提示）。
///
/// HealthKit 不告诉 app 读权限被准还是被拒（隐私设计），只能知道「请求过没有」；被拒的类型读出来就是空的。
/// 所以这里给「去健康 app 检查」的入口，而不是一个假的「已授权」。
struct HealthSection: View {
    let environment: AppEnvironment
    var embedded = false
    @State private var requested: Bool?
    @State private var isWorking = false

    var body: some View {
        if embedded {
            VStack(alignment: .leading, spacing: 12) { content }
                .textFieldStyle(.roundedBorder)
                .buttonStyle(.bordered)
                .task { requested = await environment.healthAuthorizationRequested() }
        } else {
            Section {
                content
            } header: {
                Text("Apple 健康")
            } footer: {
                Text("健康 app 不告诉第三方 app 读权限是否被拒：被拒的类型在这里读出来是空的，小人会画成线稿。去「健康 → 共享 → App」检查。")
            }
            .task { requested = await environment.healthAuthorizationRequested() }
        }
    }

    @ViewBuilder
    private var content: some View {
        LabeledContent("读取权限", value: requestedText)
        if requested != true {
            Button(isWorking ? "正在请求…" : "允许读取健康数据") {
                Task { await request() }
            }
            .disabled(isWorking || requested == nil)
        }
        if let health = URL(string: AppCoreConstants.Links.health) {
            Link("在健康 app 里检查权限", destination: health)
        }
        if environment.hasWhoopStepWrites {
            WhoopStepWriteWarning()
        }
    }

    private var requestedText: String {
        switch requested {
        case .some(true): "已请求"
        case .some(false): "未请求"
        case .none: "这台设备不支持"
        }
    }

    private func request() async {
        isWorking = true
        defer { isWorking = false }
        await environment.requestHealthAuthorizationOnce()
        await environment.ensureHealthReady()
        requested = await environment.healthAuthorizationRequested()
    }
}

/// 检测到 WHOOP 往 Apple 健康写步数（规格 4.4、10.7 第四步）：本 app 的步数只认 Apple Watch 与 iPhone（来源过滤），
/// 但 WHOOP 的写入会让健康 app 里的总数重复计数。规格 4.4 的做法是引导用户在 WHOOP 里关掉。
struct WhoopStepWriteWarning: View {
    var body: some View {
        Label {
            Text("检测到 WHOOP 在往健康写步数。本 app 只认 Apple Watch 与 iPhone 的步数，但健康 app 里的总数会重复计数。建议在 WHOOP app 的 Apple 健康权限里关掉「步数」与「锻炼」的写入。")
                .font(.footnote)
        } icon: {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.orange)
        }
    }
}
