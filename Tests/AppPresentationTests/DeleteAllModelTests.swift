import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置 › Data 的「Delete All Data」（阶段 6 Task 8，风险名单）：不可逆——确认之前**绝不**调端口；确认之后恰好一次；
/// 删除中再点不重复调用；抛错如实为 incomplete（不吞错误），取消不让「没删完」消失。
@Suite("删除全部数据模型")
@MainActor
struct DeleteAllModelTests {

    /// 本人可能做的一串操作（确认用 `confirm` 表示）。
    enum Action: String {
        case request, cancel, confirm
    }

    static func run(_ actions: [Action], on model: DeleteAllModel) async {
        for action in actions {
            switch action {
            case .request: model.requestDelete()
            case .cancel: model.cancel()
            case .confirm: await model.confirm()
            }
        }
        await settle()
    }

    /// 让主 actor 上排着的任务都跑完再断言（模型若在别处偷偷起了调端口的任务，这里会让它现形）。
    static func settle() async {
        for _ in 0..<20 {
            await Task.yield()
        }
    }

    @Test("删除：确认之前不调端口（表驱动：没请求就确认、请求后取消再确认、只请求……）")
    func neverCallsThePortBeforeConfirmation() async {
        let sequences: [(actions: [Action], phase: DeleteAllModel.Phase)] = [
            ([], .idle),
            ([.request], .confirming),
            ([.request, .request], .confirming),
            ([.confirm], .idle),
            ([.cancel, .confirm], .idle),
            ([.request, .cancel], .idle),
            ([.request, .cancel, .confirm], .idle),
            ([.request, .cancel, .cancel, .confirm, .confirm], .idle),
        ]
        for sequence in sequences {
            let port = FakeDataRightsPort()
            let model = DeleteAllModel(port: port)
            await Self.run(sequence.actions, on: model)
            #expect(port.calls.isEmpty, "\(sequence.actions.map { $0.rawValue })：不许调端口")
            #expect(model.phase == sequence.phase, "\(sequence.actions.map { $0.rawValue })")
        }
    }

    @Test("删除：requestDelete 不调端口，只进 confirming；cancel 回 idle")
    func requestOnlyAsksForConfirmation() async {
        let port = FakeDataRightsPort()
        let model = DeleteAllModel(port: port)
        #expect(model.phase == .idle)
        model.requestDelete()
        await Self.settle()
        #expect(model.phase == .confirming)
        #expect(port.calls.isEmpty)
        model.cancel()
        await Self.settle()
        #expect(model.phase == .idle)
        #expect(port.calls.isEmpty)
    }

    @Test("删除：确认之后调一次端口；成功 → done")
    func confirmCallsThePortOnce() async {
        let port = FakeDataRightsPort()
        let model = DeleteAllModel(port: port)
        model.requestDelete()
        await model.confirm()
        #expect(port.calls == ["deleteAllData"])
        #expect(model.phase == .done)
        await model.confirm()
        #expect(port.calls == ["deleteAllData"], "删完之后再点确认不再调用")
    }

    @Test("删除：抛错 → incomplete（不吞错误）；取消重试回到 incomplete；再确认又调一次，成功 → done")
    func failureIsIncompleteAndRetryable() async {
        let port = FakeDataRightsPort()
        port.deleteResult = .failure(FakePortError.scripted)
        let model = DeleteAllModel(port: port)
        model.requestDelete()
        await model.confirm()
        #expect(model.phase == .incomplete)
        #expect(port.calls == ["deleteAllData"])

        model.requestDelete()
        #expect(model.phase == .confirming)
        model.cancel()
        #expect(model.phase == .incomplete, "取消不让「没删完」的事实消失")
        #expect(port.calls == ["deleteAllData"])

        port.deleteResult = .success(())
        model.requestDelete()
        await model.confirm()
        #expect(model.phase == .done)
        #expect(port.calls == ["deleteAllData", "deleteAllData"])
    }

    @Test("删除：deleting 中再 confirm / requestDelete / cancel 都不重复调用、不改状态")
    func repeatedTapsWhileDeletingAreIgnored() async {
        let port = FakeDataRightsPort()
        port.holdsDelete = true
        let model = DeleteAllModel(port: port)
        model.requestDelete()
        let first = Task { await model.confirm() }
        while port.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.phase == .deleting)
        await model.confirm()
        model.requestDelete()
        model.cancel()
        await model.confirm()
        #expect(model.phase == .deleting)
        #expect(port.calls == ["deleteAllData"])

        port.releaseDelete()
        await first.value
        #expect(model.phase == .done)
        #expect(port.calls == ["deleteAllData"])
    }
}
