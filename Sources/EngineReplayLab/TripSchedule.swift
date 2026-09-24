import Foundation

/// 一次出行：第 start…end 夜在目的地（相对家庭时区 deltaHours）。
struct Trip: Sendable, Equatable {
    let start: Int
    let length: Int
    let deltaHours: Int

    var end: Int { start + length - 1 }
}

/// 出行排期与时差反应。
struct TripSchedule: Sendable {
    let trips: [Trip]

    func activeTrip(at night: Int) -> Trip? {
        trips.first { $0.start <= night && night <= $0.end }
    }

    /// 时差：到达（第 start 夜，方向 = delta 的符号）与返回（第 end+1 夜，方向相反）后逐夜衰减；两者取强者。
    /// 恢复天数 = |Δ| × (东向 1.0 / 西向 0.6)；当地入睡推迟 = 方向 × min(|Δ|, 3) 小时 × 强度。
    func jetlag(at night: Int) -> (intensity: Double, onsetShift: Double) {
        var best = (intensity: 0.0, onsetShift: 0.0)
        for trip in trips where abs(trip.deltaHours) >= 2 {
            for (flightNight, delta) in [(trip.start, trip.deltaHours), (trip.end + 1, -trip.deltaHours)] {
                let elapsed = night - flightNight
                guard elapsed >= 0 else { continue }
                let magnitude = Double(abs(delta))
                let recoveryDays = magnitude * (delta > 0 ? 1.0 : 0.6)
                let intensity = max(0, 1 - Double(elapsed) / recoveryDays)
                if intensity > best.intensity {
                    let direction: Double = delta > 0 ? 1 : -1
                    best = (intensity, direction * min(magnitude, 3) * 60 * intensity)
                }
            }
        }
        return best
    }
}
