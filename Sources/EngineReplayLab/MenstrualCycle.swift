import Foundation

/// 一个月经周期：第 start 夜是经期第一天，长 length 天。
struct MenstrualCycle: Sendable, Equatable {
    let start: Int
    let length: Int
}
