import Foundation
import Synchronization
import Testing
@testable import SceneRendering

/// The moving figure's frame-pacing log (`SceneFrameLog`, DEBUG launch argument `-DVFrameLog`): its summary of draw times and
/// dates. Pure logic.
@Suite("Scene frame log")
struct SceneFrameLogTests {

    @Test("A summary counts the intervals between draws, the share on the cap's 33.3 ms, the hitch time and the dates' spacing")
    func summary() {
        // 61 draws a cap's interval apart, but the 31st a 60 Hz vsync late (50 ms) and the next one back on time; the dates
        // follow the schedule (the late frame posed at its scheduled time); one pause of 2 s left out.
        var hosts: [Double] = []
        var dates: [Double] = []
        for k in 0...60 {
            let scheduled = 100 + Double(k) / 30
            hosts.append(scheduled + (k == 30 ? 1.0 / 60 : 0) + (k > 45 ? 2 : 0))
            dates.append(scheduled + 5_000 + (k > 45 ? 2 : 0))
        }
        let lines = SceneFrameLog.summary(hosts: hosts, dates: dates)
        #expect(lines.count == 4)
        #expect(lines[0].contains("draws 61") && lines[0].contains("pauses 1") && lines[0].contains("repeats 0"), "\(lines[0])")
        // 59 intervals: 57 on 33.3 ms, one of 50 ms and one of 16.7 ms.
        #expect(lines[1].contains("<25 1") && lines[1].contains("31-35 57") && lines[1].contains("45-55 1"), "\(lines[1])")
        #expect(lines[1].contains("within 2 ms of 33.3: 96.6 %"), "\(lines[1])")
        // One interval 16.7 ms over the cap in about two seconds of drawing.
        #expect(lines[2].hasPrefix("[frame-log] hitch 8."), "\(lines[2])")
        // The late frame's date is 16.7 ms behind its draw, then catches up: the dates' spacing differs from the draws' by up
        // to 16.7 ms.
        #expect(lines[3].contains("largest 16.67"), "\(lines[3])")
        #expect(SceneFrameLog.summary(hosts: [1], dates: [1]) == ["[frame-log] fewer than two draws"])
    }

    @Test("Draws are summed up once they span the window, and the window starts again from the last draw")
    func window() {
        let printed = Printed()
        let log = SceneFrameLog(window: 2) { line in printed.lines.withLock { $0.append(line) } }
        for k in 0..<90 {
            log.recordDraw(date: Double(k) / 30, at: 10 + Double(k) / 30)
        }
        let lines: [String] = printed.lines.withLock { $0 }
        #expect(lines.count == 4, "one summary after two seconds: \(lines.count) lines")
        #expect(lines.first?.contains("draws 61") == true, "\(lines.first ?? "")")
    }

    @Test("The Metal path's frames: summed up as the GPU finished them, with their own prefix, the dropped frames and the lateness counted")
    func presented() {
        let printed = Printed()
        let log = SceneFrameLog(window: 2) { line in printed.lines.withLock { $0.append(line) } }
        log.recordPresented(date: 5_000, target: 10, presented: 0)
        for k in 0..<70 {
            let presented = 10 + Double(k) / 30
            log.recordPresented(date: 5_000 + Double(k) / 30, target: presented - 0.004, presented: presented)
        }
        let lines: [String] = printed.lines.withLock { $0 }
        #expect(lines.count == 5, "one summary after two seconds of finished frames: \(lines)")
        #expect(lines.first?.hasPrefix("[frame-log metal] draws 61") == true, "\(lines.first ?? "")")
        #expect(lines.dropLast().allSatisfy { $0.hasPrefix("[frame-log metal] ") })
        #expect(lines.last?.contains("finished 61, dropped 1") == true && lines.last?.contains("median 4.0") == true, "\(lines.last ?? "")")
        let summary = SceneFrameLog.presentSummary(presented: [1, 1.0 + 1.0 / 30], targets: [0.99, 1.0 + 1.0 / 30 - 0.01], dates: [7, 7 + 1.0 / 30],
                                                   dropped: 0)
        #expect(summary.count == 5 && summary[4].contains("min 10.0") && summary[4].contains("max 10.0"), "\(summary)")
    }
}

/// The lines a log printed.
private final class Printed: Sendable {
    let lines = Mutex<[String]>([])
}
