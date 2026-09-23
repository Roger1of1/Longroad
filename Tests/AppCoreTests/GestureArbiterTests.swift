import FocusSession
import Foundation
import Testing
@testable import AppCore

@Suite("app 屏手势仲裁（规格 10.5 / 10.6）")
struct GestureArbiterTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("手势仲裁：单击小人 → 年龄行（无会话与会话中都一样）")
    func tapOnFigureShowsAgeLine() {
        #expect(GestureArbiter.action(tap: .single, onFigure: true, sessionActive: false, pendingStartAt: nil, now: now) == .showAgeLine)
        #expect(GestureArbiter.action(tap: .single, onFigure: true, sessionActive: true, pendingStartAt: nil, now: now) == .showAgeLine)
    }

    @Test("手势仲裁：单击场景 → 待开始读书；1.5 s 内再单击 → 取消，超过 → 开始")
    func cancelWindow() {
        #expect(GestureArbiter.action(tap: .single, onFigure: false, sessionActive: false, pendingStartAt: nil, now: now) == .startReading)

        let pending = now
        // 窗内（0、0.2、1.4 s）任何点击都只取消——含双击与点在小人上。
        for elapsed in [0.0, 0.2, 1.4] {
            let at = pending.addingTimeInterval(elapsed)
            #expect(GestureArbiter.action(tap: .single, onFigure: false, sessionActive: false, pendingStartAt: pending, now: at) == .cancelStartReading)
            #expect(GestureArbiter.action(tap: .double, onFigure: false, sessionActive: false, pendingStartAt: pending, now: at) == .cancelStartReading)
            #expect(GestureArbiter.action(tap: .single, onFigure: true, sessionActive: false, pendingStartAt: pending, now: at) == .cancelStartReading)
            #expect(!GestureArbiter.shouldCommitPendingStart(pendingStartAt: pending, now: at), "窗内不提交（\(elapsed) s）")
        }
        // 恰 1.5 s 与之后：该提交了；这时的点击不再取消，按「已开始」的会话处理。
        for elapsed in [1.5, 1.6, 30.0] {
            let at = pending.addingTimeInterval(elapsed)
            #expect(GestureArbiter.shouldCommitPendingStart(pendingStartAt: pending, now: at), "窗外提交（\(elapsed) s）")
            #expect(GestureArbiter.action(tap: .single, onFigure: false, sessionActive: true, pendingStartAt: pending, now: at) == .endSession)
        }
        #expect(!GestureArbiter.shouldCommitPendingStart(pendingStartAt: nil, now: now))
        #expect(FocusConstants.sitDownCancelWindow == 1.5, "取消窗与规格 10.5 的 1.5 秒同源")
    }

    @Test("手势仲裁：双击 → 运动；会话中单击场景 → 结束；会话中双击 → 无动作")
    func doubleTapAndSessionTaps() {
        #expect(GestureArbiter.action(tap: .double, onFigure: false, sessionActive: false, pendingStartAt: nil, now: now) == .startExercise)
        #expect(GestureArbiter.action(tap: .double, onFigure: true, sessionActive: false, pendingStartAt: nil, now: now) == .startExercise)
        #expect(GestureArbiter.action(tap: .single, onFigure: false, sessionActive: true, pendingStartAt: nil, now: now) == .endSession)
        #expect(GestureArbiter.action(tap: .double, onFigure: false, sessionActive: true, pendingStartAt: nil, now: now) == .none)
    }

    @Test("时钟回拨（now 早于待开始的点击）按窗内算：多给一次取消")
    func clockSkewCountsAsWithinWindow() {
        let pending = now
        #expect(GestureArbiter.action(tap: .single, onFigure: false, sessionActive: false, pendingStartAt: pending, now: pending.addingTimeInterval(-5)) == .cancelStartReading)
    }
}
