import AppCore
import AppPresentation
import Foundation
import Testing
import WhoopClient

/// WHOOP 连接视图的模型（阶段 6 Task 5；裁定 R-P6-7）：两种画法（开发者凭据表单 / 一键登录）、凭据提交规则、结果映射、
/// 已连接后才可「更换凭据」。假端口见 `Fakes/FakeWhoopConnectionPort`。
@Suite("WHOOP 连接模型")
@MainActor
struct WhoopConnectionModelTests {

    @Test("连接映射：needsReauthorization → cancelled；http(401) → rejected(401)；其他 → failed")
    func errorMapping() {
        #expect(WhoopConnectionModel.outcome(for: WhoopError.needsReauthorization) == .cancelled)
        #expect(WhoopConnectionModel.outcome(for: WhoopError.http(status: 401)) == .rejected(status: 401))
        #expect(WhoopConnectionModel.outcome(for: WhoopError.rateLimited(resetAfter: 60)) == .failed)
        #expect(WhoopConnectionModel.outcome(for: WhoopError.missingCredentials) == .failed)
        #expect(WhoopConnectionModel.outcome(for: FakePortError.scripted) == .failed)
    }

    @Test("连接映射经模型：存凭据抛错 → credentialsNotSaved（不走授权）；授权被拒 → rejected；取消 → cancelled；成功 → connected")
    func outcomesThroughTheModel() async {
        let notSaved = FakeWhoopConnectionPort()
        notSaved.saveResult = .failure(WhoopError.keychain(status: -25_300))
        let first = WhoopConnectionModel(port: notSaved)
        first.clientID = "client"
        first.clientSecret = "secret"
        await first.saveAndConnect()
        #expect(first.outcome == .credentialsNotSaved)
        #expect(notSaved.calls == ["saveWhoopCredentials"], "存不上就不走授权")
        #expect(first.clientSecret == "secret", "存不上时 Secret 留着让本人再试")

        let rejected = FakeWhoopConnectionPort(state: .credentialsSaved)
        rejected.connectResult = .failure(WhoopError.http(status: 401))
        let second = WhoopConnectionModel(port: rejected)
        await second.connect()
        #expect(second.outcome == .rejected(status: 401))

        let cancelled = FakeWhoopConnectionPort(state: .credentialsSaved)
        cancelled.connectResult = .failure(WhoopError.needsReauthorization)
        let third = WhoopConnectionModel(port: cancelled)
        await third.connect()
        #expect(third.outcome == .cancelled)

        let fine = FakeWhoopConnectionPort()
        let fourth = WhoopConnectionModel(port: fine)
        fourth.clientID = "client"
        await fourth.saveAndConnect()
        #expect(fourth.outcome == .connected)
        #expect(fine.calls == ["saveWhoopCredentials", "connectWhoop"])
        #expect(fourth.isConnected)
        #expect(!fourth.isWorking)
    }

    @Test("凭据表单：Client ID 空白不可提交；Secret 空按公共客户端保存（端口收到空串）；成功保存后清空 Secret")
    func credentialRules() async {
        let port = FakeWhoopConnectionPort()
        let model = WhoopConnectionModel(port: port)
        #expect(model.showsCredentialForm)
        model.clientID = "   "
        model.clientSecret = "secret"
        #expect(!model.canSubmitCredentials)
        await model.saveAndConnect()
        #expect(port.calls.isEmpty, "Client ID 空白不调用端口")

        model.clientID = "client-id"
        model.clientSecret = ""
        #expect(model.canSubmitCredentials)
        await model.saveAndConnect()
        #expect(port.savedCredentials.count == 1)
        #expect(port.savedCredentials.first?.clientID == "client-id")
        #expect(port.savedCredentials.first?.clientSecret == "", "空 Secret = 公共客户端，端口收到空串")

        let withSecret = FakeWhoopConnectionPort()
        let other = WhoopConnectionModel(port: withSecret)
        other.clientID = "client-id"
        other.clientSecret = "s3cret"
        await other.saveAndConnect()
        #expect(withSecret.savedCredentials.first?.clientSecret == "s3cret")
        #expect(other.clientSecret.isEmpty, "成功保存后立即清掉内存里的 Secret")
    }

    @Test("oneTap：showsCredentialForm 为 false，connect 直接调端口")
    func oneTapSkipsTheForm() async {
        let port = FakeWhoopConnectionPort(state: .notConfigured, method: .oneTap)
        let model = WhoopConnectionModel(port: port)
        #expect(!model.showsCredentialForm)
        #expect(model.offersConnect)
        #expect(!model.offersCredentialEditing)
        model.editCredentials()
        #expect(!model.showsCredentialForm, "一键登录没有凭据表单")
        await model.submit()
        #expect(port.calls == ["connectWhoop"])
        #expect(port.savedCredentials.isEmpty)
        #expect(model.outcome == .connected)
        #expect(!model.offersConnect, "连上之后不再给连接按钮")
    }

    @Test("已连接后 editCredentials 才重新显示表单；取消收起表单")
    func editingCredentialsAfterConnecting() {
        let port = FakeWhoopConnectionPort(state: .connected)
        let model = WhoopConnectionModel(port: port)
        #expect(!model.showsCredentialForm)
        #expect(!model.offersConnect)
        #expect(model.offersCredentialEditing)
        model.editCredentials()
        #expect(model.showsCredentialForm)
        #expect(model.canCancelEditing)
        #expect(!model.offersCredentialEditing)
        model.cancelEditing()
        #expect(!model.showsCredentialForm)
    }

    @Test("凭据已存或要重连：不显示表单，给直接连接的按钮；没配置过时没有「取消」")
    func connectWithoutTheForm() async {
        for state in [WhoopConnectionState.credentialsSaved, .needsReauthorization] {
            let port = FakeWhoopConnectionPort(state: state)
            let model = WhoopConnectionModel(port: port)
            #expect(!model.showsCredentialForm, "\(state)")
            #expect(model.offersConnect, "\(state)")
            await model.submit()
            #expect(port.calls == ["connectWhoop"], "\(state)")
        }
        let fresh = WhoopConnectionModel(port: FakeWhoopConnectionPort())
        #expect(fresh.showsCredentialForm)
        #expect(!fresh.canCancelEditing)
        #expect(!fresh.offersConnect)
    }
}
