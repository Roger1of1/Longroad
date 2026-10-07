import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置 › Data 的「Share Diagnostics」（阶段 6 Task 8）：只在本人点按时生成（构造与读状态都不生成）；生成调一次端口、给出全文；
/// 生成中再点不重复调用；关掉即丢弃（生成中关掉的，结果回来也不显示）。
@Suite("运行报告模型")
@MainActor
struct DiagnosticsModelTests {

    static let sample = "# Longroad diagnostics\n- app 1.0 (42)\n- events 120\n"

    @Test("诊断：构造与读状态都不生成（不调端口）")
    func constructionDoesNotGenerate() async {
        let port = FakeDataRightsPort()
        port.report = Self.sample
        let model = DiagnosticsModel(port: port)
        #expect(model.report == nil)
        #expect(!model.isGenerating)
        for _ in 0..<20 {
            await Task.yield()
        }
        #expect(port.calls.isEmpty, "构造、读状态都不生成，没有后台生成")
        model.discard()
        #expect(port.calls.isEmpty, "关掉一份还没生成的报告也不生成")
    }

    @Test("诊断：generate 调用一次端口，给出全文")
    func generateCallsPortOnce() async {
        let port = FakeDataRightsPort()
        port.report = Self.sample
        let model = DiagnosticsModel(port: port)
        await model.generate()
        #expect(port.calls == ["diagnosticsReport"])
        #expect(model.report == Self.sample)
        #expect(!model.isGenerating)
    }

    @Test("诊断：生成中再点不重复调用；结果回来照常显示")
    func repeatedTapsWhileGeneratingAreIgnored() async {
        let port = FakeDataRightsPort()
        port.report = Self.sample
        port.holdsDiagnostics = true
        let model = DiagnosticsModel(port: port)
        let first = Task { await model.generate() }
        while port.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.isGenerating)
        #expect(model.report == nil)
        await model.generate()
        await model.generate()
        #expect(port.calls == ["diagnosticsReport"])

        port.releaseDiagnostics()
        await first.value
        #expect(model.report == Self.sample)
        #expect(!model.isGenerating)
        #expect(port.calls == ["diagnosticsReport"])
    }

    @Test("诊断：discard 清空；之后再点重新生成")
    func discardClearsReport() async {
        let port = FakeDataRightsPort()
        port.report = Self.sample
        let model = DiagnosticsModel(port: port)
        await model.generate()
        model.discard()
        #expect(model.report == nil)
        #expect(port.calls == ["diagnosticsReport"], "丢弃不调端口")
        await model.generate()
        #expect(model.report == Self.sample)
        #expect(port.calls == ["diagnosticsReport", "diagnosticsReport"])
    }

    @Test("诊断：生成中关掉，结果回来也不显示")
    func discardWhileGeneratingDropsTheResult() async {
        let port = FakeDataRightsPort()
        port.report = Self.sample
        port.holdsDiagnostics = true
        let model = DiagnosticsModel(port: port)
        let first = Task { await model.generate() }
        while port.calls.isEmpty {
            await Task.yield()
        }
        model.discard()
        port.releaseDiagnostics()
        await first.value
        #expect(model.report == nil)
        #expect(!model.isGenerating)
    }

    @Test("诊断：生成中关掉又马上点开，不再调端口，在飞的那份照常显示")
    func reopenWhileGeneratingShowsTheInFlightReport() async {
        let port = FakeDataRightsPort()
        port.report = Self.sample
        port.holdsDiagnostics = true
        let model = DiagnosticsModel(port: port)
        let first = Task { await model.generate() }
        while port.calls.isEmpty {
            await Task.yield()
        }
        model.discard()
        await model.generate()
        port.releaseDiagnostics()
        await first.value
        #expect(model.report == Self.sample)
        #expect(port.calls == ["diagnosticsReport"])
    }
}
