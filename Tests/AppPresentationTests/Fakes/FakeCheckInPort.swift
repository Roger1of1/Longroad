import AppPresentation
import Foundation
import Insights
import VitalsCore

/// 假「我的感觉」端口：打卡与「身体不适」的改动记下、结果可编排（给了错误就抛）。
@MainActor
final class FakeCheckInPort: CheckInPort {
    var latest: FeelCheckIn?
    var tag: UserStateTag?
    /// What Home's pages hear of the mark (`unwellMark()`), set by hand: how it follows from the marks is `UnwellMarkTests`'.
    var mark: UnwellMark = .off
    var recordError: (any Error)?
    var tagError: (any Error)?
    var now = Date(timeIntervalSince1970: 1_790_000_000)
    /// Runs while a check-in is being written: what a second touch meets.
    var whileRecording: (@MainActor () async -> Void)?
    private(set) var calls: [String] = []
    private(set) var recorded: [(feel: Int, energy: Int?, exposure: CheckInExposure?)] = []

    func recordFeelCheckIn(feel: Int, energy: Int?, exposure: CheckInExposure?) async throws {
        calls.append("record")
        await whileRecording?()
        if let recordError { throw recordError }
        recorded.append((feel: feel, energy: energy, exposure: exposure))
        latest = FeelCheckIn(
            id: "feel.\(recorded.count)", recordedAt: now, timezoneOffset: 0, slot: .morning, feel: feel, energy: energy, entry: .app,
            exposure: exposure
        )
    }

    func latestCheckInToday() async -> FeelCheckIn? {
        latest
    }

    func activeUnwellTag() async -> UserStateTag? {
        tag
    }

    func unwellMark() async -> UnwellMark {
        mark
    }

    func beginUnwell() async throws {
        calls.append("begin")
        if let tagError { throw tagError }
        tag = UserStateTag(id: "state.1", kind: .feelingUnwell, firstDay: now, lastDay: nil, createdAt: now, source: .userTag)
    }

    func endUnwell(id: String) async throws {
        calls.append("end \(id)")
        if let tagError { throw tagError }
        tag = nil
    }

    func removeUnwell(id: String) async throws {
        calls.append("remove \(id)")
        if let tagError { throw tagError }
        tag = nil
    }
}
