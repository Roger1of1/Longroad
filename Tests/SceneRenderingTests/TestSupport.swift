import CoreGraphics
import Foundation

/// 浮点断言（阶段 3 计划 Global Constraints：容差显式写出）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

func isApproximatelyEqual(_ a: CGPoint, _ b: CGPoint, tolerance: Double) -> Bool {
    isApproximatelyEqual(a.x, b.x, tolerance: tolerance) && isApproximatelyEqual(a.y, b.y, tolerance: tolerance)
}

/// 固定参考时刻，测试不读时钟。
let referenceDate = Date(timeIntervalSince1970: 1_790_000_000)

func minutes(_ value: Double, after origin: Date = referenceDate) -> Date {
    origin.addingTimeInterval(value * 60)
}
