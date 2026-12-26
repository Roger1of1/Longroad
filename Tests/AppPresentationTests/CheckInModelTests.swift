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
        let model = CheckInModel(port: port, exposure: nil)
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
        let model = CheckInModel(port: port, exposure: nil)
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
        let other = CheckInModel(port: failing, exposure: nil)
        other.feel = 1
        #expect(await other.record() == false)
        #expect(other.failure == .recordFailed)
        #expect(!other.isWorking)
    }

    @Test("LP6 exposure: the picture's exposure given when the sheet opens goes with every check-in recorded from it")
    func recordCarriesExposure() async {
        let port = FakeCheckInPort()
        let exposure = CheckInExposure(
            shownAt: port.now.addingTimeInterval(-20), sky: .cloudy, spirit: .steady, snapshotGeneratedAt: port.now.addingTimeInterval(-300),
            sceneVersion: "3.9.0"
        )
        let model = CheckInModel(port: port, exposure: exposure)
        #expect(model.exposure == exposure)
        model.feel = 3
        #expect(await model.record())
        model.feel = 2
        model.energy = 1
        #expect(await model.record())
        #expect(port.recorded.map(\.exposure) == [exposure, exposure])
        #expect(model.latestToday?.exposure == exposure)

        let unknown = FakeCheckInPort()
        let blank = CheckInModel(port: unknown, exposure: nil)
        blank.feel = 5
        #expect(await blank.record())
        #expect(unknown.recorded.count == 1 && unknown.recorded.first?.exposure == nil)
    }

    // MARK: - The quick note (D-UI-30, 26 December 2026)

    @Test("The quick note: one touch on a face keeps the feeling at once, without an energy, with the picture it was opened over; the next touch is another check-in")
    func oneTouch() async {
        let port = FakeCheckInPort()
        let exposure = CheckInExposure(
            shownAt: port.now.addingTimeInterval(-3), sky: .rain, spirit: .low, snapshotGeneratedAt: port.now.addingTimeInterval(-300),
            sceneVersion: "3.9.0"
        )
        let model = CheckInModel(port: port, exposure: exposure)
        await model.load()
        #expect(model.ringed == nil, "nothing was said today")
        // An energy chosen before (the full sheet's) is not carried into a note that did not ask for it.
        model.energy = 2
        #expect(await model.keep(feel: 4))
        #expect(port.recorded.count == 1 && port.recorded.first?.feel == 4 && port.recorded.first?.energy == nil)
        #expect(port.recorded.first?.exposure == exposure && model.latestToday?.feel == 4 && model.ringed == 4 && model.failure == nil)
        #expect(await model.keep(feel: 2))
        #expect(port.recorded.map(\.feel) == [4, 2] && model.ringed == 2)

        // Opened again the same day, the last face is ringed.
        let again = CheckInModel(port: port, exposure: nil)
        await again.load()
        #expect(again.ringed == 2 && again.feel == nil)
    }

    @Test("The quick note that could not be kept says so, and the ring goes back to the face of before")
    func oneTouchFails() async {
        let port = FakeCheckInPort()
        let model = CheckInModel(port: port, exposure: nil)
        await model.keep(feel: 5)
        port.recordError = CocoaError(.fileWriteUnknown)
        #expect(await model.keep(feel: 1) == false)
        #expect(model.failure == .recordFailed && model.ringed == 5 && !model.isWorking)
        port.recordError = nil
        #expect(await model.keep(feel: 1))
        #expect(model.failure == nil && model.ringed == 1)
    }

    @Test("While one note is being written a second touch does nothing: the first face stays ringed and is the one that is kept")
    func oneTouchAtATime() async {
        let port = FakeCheckInPort()
        let model = CheckInModel(port: port, exposure: nil)
        var second: Bool?
        port.whileRecording = {
            port.whileRecording = nil
            second = await model.keep(feel: 1)
        }
        #expect(await model.keep(feel: 3))
        #expect(second == false && port.recorded.map(\.feel) == [3] && model.ringed == 3)
    }

    @Test("身体不适：开始一段（已有就不重复开）、好些了结束在今天、删掉；没改成说一句，状态照端口重读")
    func unwellTag() async {
        let port = FakeCheckInPort()
        let model = CheckInModel(port: port, exposure: nil)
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

    @Test("A touch on the row of either sheet sets the unwell mark, and the next one says that they feel better")
    func unwellRow() async {
        let port = FakeCheckInPort()
        let model = CheckInModel(port: port, exposure: nil)
        await model.load()
        await model.toggleUnwell()
        #expect(port.calls == ["begin"] && model.unwell?.id == "state.1")
        await model.toggleUnwell()
        #expect(port.calls == ["begin", "end state.1"] && model.unwell == nil)
    }
}
