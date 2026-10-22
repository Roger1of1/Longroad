import Foundation

enum RunnerTiming {
    static let targetFramesPerSecond = 30
    static let laneCount = targetFramesPerSecond * 2
    static let frameDuration = 1.0 / Double(targetFramesPerSecond)
    static let widgetKind = "LongroadRunner30"

    static func referenceDate(for date: Date) -> Date {
        let minute = (date.timeIntervalSince1970 / 60).rounded(.down) * 60
        return Date(timeIntervalSince1970: minute - 60)
    }
}
