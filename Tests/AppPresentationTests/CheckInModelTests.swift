import AppPresentation
import Foundation
import Insights
import Testing
import VitalsCore

/// 「我的感觉」（2026-10-08）：一键感觉打卡（R-P7-40）与「身体不适」的开始 / 好些了 / 删掉（R-P7-25）的页面判定。
@Suite("我的感觉模型")
@MainActor
struct CheckInModelTests {

    @Test("打开时读今天最后一条打卡与进行中的不适；没选感觉不能记、不调端口")
    func loadAndGuard() async {
        let port = FakeCheckInPort()
        port.tag = UserStateTag(
            id: "state.9", kind: .feelingUnwell, firstDay: port.now, lastDay: nil, createdAt: port.now, source: .userTag
        )
        let model = CheckInModel(port: port)
        await model.load()
        #expect(model.unwell?.id == "state.9")
        #expect(model.latestToday == nil)
        #expect(!model.canRecord)
        #expect(await model.record() == false)
        #expect(port.calls.isEmpty)
    }

    @Test("选了感觉与精力 → 记一次、换成刚记的那条；失败 → 说一句、不算记下")
    func recordCheckIn() async {
        let port = FakeCheckInPort()
        let model = CheckInModel(port: port)
        model.feel = 4
        model.energy = 2
        #expect(model.canRecord)
        #expect(await model.record())
        #expect(port.recorded.count == 1)
        #expect(port.recorded.first?.feel == 4 && port.recorded.first?.energy == 2)
        #expect(model.latestToday?.feel == 4)
        #expect(model.failure == nil)

        let failing = FakeCheckInPort()
        failing.recordError = CocoaError(.fileWriteUnknown)
        let other = CheckInModel(port: failing)
        other.feel = 1
        #expect(await other.record() == false)
        #expect(other.failure == .recordFailed)
        #expect(!other.isWorking)
    }

    @Test("身体不适：开始一段（已有就不重复开）、好些了结束在今天、删掉；没改成说一句，状态照端口重读")
    func unwellTag() async {
        let port = FakeCheckInPort()
        let model = CheckInModel(port: port)
        await model.load()
        await model.markUnwell()
        #expect(model.unwell?.id == "state.1")
        await model.markUnwell()
        #expect(port.calls == ["begin"], "已经有进行中的一段，不重复开")

        await model.markBetter()
        #expect(port.calls.last == "end state.1")
        #expect(model.unwell == nil)

        await model.markUnwell()
        await model.removeUnwellMark()
        #expect(port.calls.last == "remove state.1")
        #expect(model.unwell == nil)

        port.tagError = CocoaError(.fileWriteUnknown)
        await model.markUnwell()
        #expect(model.failure == .tagFailed)
        #expect(model.unwell == nil)
        // 没有进行中的一段时「好些了」与「删掉」什么也不做。
        let before = port.calls
        await model.markBetter()
        await model.removeUnwellMark()
        #expect(port.calls == before)
    }

    @Test("时段小字的时区取端口记下时用的那个，不取系统此刻的时区")
    func timeZoneFollowsPort() {
        let port = FakeCheckInPort()
        port.timeZone = TimeZone(secondsFromGMT: 9 * 3_600)!
        let model = CheckInModel(port: port)
        #expect(model.timeZone.secondsFromGMT(for: port.now) == 9 * 3_600)
        port.timeZone = TimeZone(secondsFromGMT: -10 * 3_600)!
        #expect(model.timeZone.secondsFromGMT(for: port.now) == -10 * 3_600)
    }
}
