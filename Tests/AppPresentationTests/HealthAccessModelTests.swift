import AppPresentation
import Foundation
import Testing

/// Apple 健康授权视图的模型（阶段 6 Task 5）：只知道「请求过没有」，nil = 设备不支持；申请之后重读状态。假端口见 `Fakes/FakeHealthAccessPort`。
@Suite("健康授权模型")
@MainActor
struct HealthAccessModelTests {

    @Test("健康：请求后 requested 变 true；申请经端口一次，之后重读状态")
    func requestFlipsRequested() async {
        let port = FakeHealthAccessPort()
        let model = HealthAccessModel(port: port)
        #expect(!model.hasLoaded)
        #expect(!model.offersRequest, "读到状态之前不给按钮")
        await model.load()
        #expect(model.requested == false)
        #expect(model.offersRequest)
        await model.request()
        #expect(model.requested == true)
        #expect(!model.offersRequest)
        #expect(port.calls == ["healthAuthorizationRequested", "requestHealthAccess", "healthAuthorizationRequested"])
    }

    @Test("健康：端口给 nil → 不支持，不给按钮，也不申请")
    func unsupportedDevice() async {
        let port = FakeHealthAccessPort()
        port.requested = nil
        let model = HealthAccessModel(port: port)
        await model.load()
        #expect(model.requested == nil)
        #expect(!model.isSupported)
        #expect(!model.offersRequest)
        await model.request()
        #expect(!port.calls.contains("requestHealthAccess"))
    }

    @Test("\"Use my data\" goes through its own call, also where Health was asked for before and on a device without it (D-UI-25)")
    func startUsing() async {
        for requested in [Bool?.some(false), .some(true), .none] {
            let port = FakeHealthAccessPort()
            port.requested = requested
            let model = HealthAccessModel(port: port)
            await model.startUsing()
            #expect(port.calls == ["startUsingHealth", "healthAuthorizationRequested"], "\(String(describing: requested))")
            #expect(model.requested == (requested == nil ? nil : true))
            #expect(!model.isRequesting && !model.offersRequest)
        }
    }

    @Test("健康：早已请求过的人读到状态后直接是已请求")
    func alreadyRequested() async {
        let port = FakeHealthAccessPort()
        port.requested = true
        let model = HealthAccessModel(port: port)
        await model.load()
        #expect(model.requested == true)
        #expect(!model.offersRequest)
    }
}
