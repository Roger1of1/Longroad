import Foundation

extension SceneSchedule {

    /// `SceneSchedule` 的时刻序列：`start`，之后按时间顺序合并 `transitions`（已升序、都晚于 `start`）与 `start + k × interval`；
    /// 两者撞在同一时刻只给一次。每分钟的那一支没有尽头，序列无尽（`TimelineView` 按需往后取）。
    public struct Entries: Sequence, IteratorProtocol, Sendable {
        private var nextTick: Date
        private var transitions: ArraySlice<Date>
        private let interval: TimeInterval

        init(start: Date, transitions: [Date], interval: TimeInterval) {
            nextTick = start
            self.transitions = transitions[...]
            // 间隔非正时退回一分钟，免得序列原地打转。
            self.interval = interval > 0 ? interval : 60
        }

        public mutating func next() -> Date? {
            if let transition = transitions.first, transition <= nextTick {
                transitions.removeFirst()
                if transition == nextTick {
                    nextTick = nextTick.addingTimeInterval(interval)
                }
                return transition
            }
            let tick = nextTick
            nextTick = nextTick.addingTimeInterval(interval)
            return tick
        }
    }
}
