import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置 WHOOP 页的断开（阶段 6 Task 6）：两种方式各调用一次端口；抛错 → incomplete（没删干净，下次打开接着删）；进行中再点不重复调用。
@Suite("WHOOP 断开模型")
@MainActor
struct WhoopDisconnectModelTests {

    @Test("断开：两种方式各调用一次 disconnectWhoop(mode:)，成功 → disconnected(方式)")
    func eachModeCallsThePortOnce() async {
        for mode in WhoopDisconnectMode.allCases {
            let port = FakeWhoopConnectionPort(state: .connected)
            let model = WhoopDisconnectModel(port: port)
            #expect(model.result == nil && !model.isWorking)
            await model.disconnect(mode)
            #expect(port.calls == ["disconnectWhoop(\(mode.rawValue))"])
            #expect(model.result == .disconnected(mode))
            #expect(!model.isWorking)
        }
    }

    @Test("断开：抛错 → incomplete；再试成功后换成 disconnected")
    func failureIsIncomplete() async {
        let port = FakeWhoopConnectionPort(state: .connected)
        port.disconnectResult = .failure(FakePortError.scripted)
        let model = WhoopDisconnectModel(port: port)
        await model.disconnect(.deleteWhoopData)
        #expect(model.result == .incomplete)
        #expect(!model.isWorking)

        port.disconnectResult = .success(())
        await model.disconnect(.deleteWhoopData)
        #expect(model.result == .disconnected(.deleteWhoopData))
        #expect(port.calls == ["disconnectWhoop(deleteWhoopData)", "disconnectWhoop(deleteWhoopData)"])
    }

    @Test("断开：进行中重复点（同一方式或另一方式）不再调用端口")
    func repeatedTapsWhileWorkingAreIgnored() async {
        let port = FakeWhoopConnectionPort(state: .connected)
        port.holdsDisconnect = true
        let model = WhoopDisconnectModel(port: port)
        let first = Task { await model.disconnect(.keepHistory) }
        while port.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.isWorking)
        await model.disconnect(.keepHistory)
        await model.disconnect(.deleteWhoopData)
        #expect(port.calls == ["disconnectWhoop(keepHistory)"])

        port.releaseDisconnect()
        await first.value
        #expect(model.result == .disconnected(.keepHistory))
        #expect(!model.isWorking)
        #expect(port.calls == ["disconnectWhoop(keepHistory)"])
    }
}
