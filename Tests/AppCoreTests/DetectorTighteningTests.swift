import Foundation
import Testing
@testable import AppCore

/// PPV 收紧（规格 7.4「PPV < 50% 的检测器自动收紧阈值」；阶段 4 Task 12 规则 D）：每层按时间折叠，窗口 = 上次收紧之后最近 10 条；
/// ≥ 6 条且有用率 < 0.5 → 升一级并清窗；两次收紧至少隔 56 天；最多两级；只收紧不放宽。
@Suite("PPV 收紧（规格 7.4）")
struct DetectorTighteningTests {
    static let day: TimeInterval = 86_400
    static let origin = Fixture.at(day: 0, hour: 12)

    /// 第 `day` 天中午的一条反馈；每条默认是不同的通知。
    static func feedback(_ layer: NotificationLayer, useful: Bool, day: Double, id: String? = nil) -> NotificationFeedback {
        NotificationFeedback(
            notificationID: id ?? "\(layer.rawValue).\(day)", layer: layer, useful: useful,
            at: origin.addingTimeInterval(day * Self.day)
        )
    }

    static func irrelevant(_ layer: NotificationLayer = .acute, days: [Double]) -> [NotificationFeedback] {
        days.map { feedback(layer, useful: false, day: $0) }
    }

    @Test("≥ 6 条且有用率 < 0.5 → 升一级并清窗；5 条不判；恰好一半不收紧；窗口只看最近 10 条")
    func tightensAtSixWithLowUsefulRate() {
        let five = Self.irrelevant(days: [0, 1, 2, 3, 4])
        #expect(DetectorTightening.levels(feedback: five)[.acute] == 0)
        let six = five + Self.irrelevant(days: [5])
        #expect(DetectorTightening.levels(feedback: six) == [.acute: 1, .longTerm: 0, .behavior: 0])

        // 清窗：第 5 天收紧后，第 70–74 天的 5 条不够 6 条；第 75 天第 6 条（距上次 70 天）→ 二级。
        let refill = six + Self.irrelevant(days: [70, 71, 72, 73, 74])
        #expect(DetectorTightening.levels(feedback: refill)[.acute] == 1, "清窗后只有 5 条")
        #expect(DetectorTightening.levels(feedback: refill + Self.irrelevant(days: [75]))[.acute] == 2)

        // 恰好一半（3 / 6）不收紧；2 / 6 收紧。
        let half = (0..<3).map { Self.feedback(.longTerm, useful: true, day: Double($0)) } + Self.irrelevant(.longTerm, days: [3, 4, 5])
        #expect(DetectorTightening.levels(feedback: half)[.longTerm] == 0)
        let third = (0..<2).map { Self.feedback(.longTerm, useful: true, day: Double($0)) } + Self.irrelevant(.longTerm, days: [2, 3, 4, 5])
        #expect(DetectorTightening.levels(feedback: third)[.longTerm] == 1)

        // 最近 10 条：先 10 条有用，再 6 条无关——第 6 条无关时窗里是 4 有用 + 6 无关（0.4）→ 收紧；第 5 条时 5 + 5（0.5）还不收紧。
        let useful = (0..<10).map { Self.feedback(.behavior, useful: true, day: Double($0)) }
        #expect(DetectorTightening.levels(feedback: useful + Self.irrelevant(.behavior, days: [10, 11, 12, 13, 14]))[.behavior] == 0)
        #expect(DetectorTightening.levels(feedback: useful + Self.irrelevant(.behavior, days: [10, 11, 12, 13, 14, 15]))[.behavior] == 1)

        // 输入顺序无关：按反馈时刻折叠。
        #expect(DetectorTightening.levels(feedback: six.reversed()) == DetectorTightening.levels(feedback: six))
    }

    @Test("两次收紧至少隔 56 天")
    func secondTighteningWaitsFiftySixDays() {
        let first = Self.irrelevant(days: [0, 1, 2, 3, 4, 5])                   // 第 5 天一级
        let soon = first + Self.irrelevant(days: [10, 11, 12, 13, 14, 15, 20, 30])
        #expect(DetectorTightening.levels(feedback: soon)[.acute] == 1, "窗口早就满足，但距上次不到 56 天")
        #expect(DetectorTightening.levels(feedback: soon + Self.irrelevant(days: [60]))[.acute] == 1, "第 60 天距第 5 天 55 天")
        #expect(DetectorTightening.levels(feedback: soon + Self.irrelevant(days: [61]))[.acute] == 2, "第 61 天距第 5 天 56 天")
    }

    @Test("最多两级；只收紧不放宽；各层独立；同一条通知反馈多次只算最后一次")
    func capsAtTwoLevelsAndNeverLoosens() {
        let batches = [0.0, 60, 120, 180].flatMap { start in Self.irrelevant(days: (0..<6).map { start + Double($0) }) }
        #expect(DetectorTightening.levels(feedback: batches)[.acute] == 2)
        let thenUseful = batches + (200..<230).map { Self.feedback(.acute, useful: true, day: Double($0)) }
        #expect(DetectorTightening.levels(feedback: thenUseful) == [.acute: 2, .longTerm: 0, .behavior: 0])

        // 同一条通知点了六次「无关」：只算一条，不够 6 条。
        let repeated = (0..<6).map { Self.feedback(.acute, useful: false, day: Double($0), id: "acute.c100") }
        #expect(DetectorTightening.levels(feedback: repeated)[.acute] == 0)
        // 改主意：先「无关」后「有用」，按最后一次算。
        let changed = Self.irrelevant(days: [0, 1, 2, 3, 4]) + [
            Self.feedback(.acute, useful: false, day: 5, id: "acute.x"), Self.feedback(.acute, useful: true, day: 6, id: "acute.x"),
        ]
        #expect(DetectorTightening.levels(feedback: changed)[.acute] == 1, "5 无关 + 1 有用：有用率 1/6 仍收紧")
        let flipped = Self.irrelevant(days: [0, 1, 2]) + [
            Self.feedback(.acute, useful: false, day: 3, id: "a"), Self.feedback(.acute, useful: false, day: 4, id: "b"),
            Self.feedback(.acute, useful: false, day: 5, id: "c"),
            Self.feedback(.acute, useful: true, day: 6, id: "a"), Self.feedback(.acute, useful: true, day: 7, id: "b"),
            Self.feedback(.acute, useful: true, day: 8, id: "c"),
        ]
        #expect(DetectorTightening.levels(feedback: flipped)[.acute] == 0, "3 无关 + 3 改成有用：一半，不收紧")
    }
}
