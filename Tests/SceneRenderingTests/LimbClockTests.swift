import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// 肢体动画时钟（阶段 6 Task 9，裁定 R-P6-6）：由 AppCore 的 `KeyframeClock` 迁入渲染层，必须与迁移前逐位相同。
@Suite("肢体动画时钟 LimbClock")
struct LimbClockTests {

    private static let go = SceneConstants.Scene.SpiritByTier.go
    private static let steady = SceneConstants.Scene.SpiritByTier.steady
    private static let care = SceneConstants.Scene.SpiritByTier.care
    private static let recover = SceneConstants.Scene.SpiritByTier.recover

    /// 三个时刻：小时刻、真实时刻（约 2026 年）、负时刻（参考日之前）。
    private static let times: [Double] = [1_000.25, 812_345_678.9, -3_600.3]

    private struct Golden {
        let posture: Posture
        let spirit: Spirit
        let phases: [Double]
    }

    /// 迁移前 `KeyframeClock.phase(at:posture:spirit:)` 在 `times` 上的值（2026-10-07 用迁移前的原文与原常量算出，最短往返十进制写法：
    /// 字面量解析回来与原值逐位相同）。只有乘法、取整与减法，IEEE 754 逐位确定，不随平台变。
    private static let golden: [Golden] = [
        Golden(posture: .standing, spirit: go, phases: [0.05500000000003524, 0.3580000400543213, 0.9339999999998554]),
        Golden(posture: .standing, spirit: steady, phases: [0.05000000000001137, 0.7800000011920929, 0.9399999999999409]),
        Golden(posture: .standing, spirit: care, phases: [0.045000000000015916, 0.2019999921321869, 0.9459999999999127]),
        Golden(posture: .standing, spirit: recover, phases: [0.040000000000020464, 0.6240000128746033, 0.9519999999998845]),
        Golden(posture: .walking, spirit: go, phases: [0.27500000000009095, 0.7900000810623169, 0.669999999999618]),
        Golden(posture: .walking, spirit: steady, phases: [0.25, 0.8999999761581421, 0.6999999999998181]),
        Golden(posture: .walking, spirit: care, phases: [0.22500000000002274, 0.009999990463256836, 0.7299999999995634]),
        Golden(posture: .walking, spirit: recover, phases: [0.20000000000004547, 0.12000000476837158, 0.7599999999997635]),
        Golden(posture: .reading, spirit: go, phases: [0.06875000000002274, 0.6975000202655792, 0.9174999999999045]),
        Golden(posture: .reading, spirit: steady, phases: [0.0625, 0.7249999940395355, 0.9249999999999545]),
        Golden(posture: .reading, spirit: care, phases: [0.056250000000005684, 0.7524999976158142, 0.9324999999998909]),
        Golden(posture: .reading, spirit: recover, phases: [0.05000000000001137, 0.7800000011920929, 0.9399999999999409]),
        Golden(posture: .running, spirit: go, phases: [0.4125000000001364, 0.18500018119812012, 0.5049999999991996]),
        Golden(posture: .running, spirit: steady, phases: [0.375, 0.34999990463256836, 0.5499999999992724]),
        Golden(posture: .running, spirit: care, phases: [0.33750000000009095, 0.5149998664855957, 0.5949999999993452]),
        Golden(posture: .running, spirit: recover, phases: [0.3000000000001819, 0.6800000667572021, 0.6399999999994179]),
        Golden(posture: .resting, spirit: go, phases: [0.05500000000003524, 0.3580000400543213, 0.9339999999998554]),
        Golden(posture: .resting, spirit: steady, phases: [0.05000000000001137, 0.7800000011920929, 0.9399999999999409]),
        Golden(posture: .resting, spirit: care, phases: [0.045000000000015916, 0.2019999921321869, 0.9459999999999127]),
        Golden(posture: .resting, spirit: recover, phases: [0.040000000000020464, 0.6240000128746033, 0.9519999999998845]),
    ]

    @Test("与迁移前的 KeyframeClock 黄金值逐位相同（五种姿态 × 四档精神头 × 三个时刻）")
    func matchesPreMigrationGoldenValues() {
        #expect(Self.golden.count == Posture.allCases.count * 4)
        #expect(Set(Self.golden.map { $0.posture }) == Set(Posture.allCases))
        for row in Self.golden {
            for (index, seconds) in Self.times.enumerated() {
                let phase = LimbClock.phase(at: Date(timeIntervalSinceReferenceDate: seconds), posture: row.posture, spirit: row.spirit)
                #expect(
                    phase.bitPattern == row.phases[index].bitPattern,
                    "\(row.posture) cadence \(row.spirit.cadenceScale) t = \(seconds)：\(phase) ≠ \(row.phases[index])"
                )
            }
        }
    }

    @Test("基准频率按姿态：走 1.0、跑 1.5、翻书 0.25、站与歇 0.2 Hz（裁定，随迁）")
    func baseFrequencies() {
        #expect(LimbClock.baseFrequency(for: .walking) == 1.0)
        #expect(LimbClock.baseFrequency(for: .running) == 1.5)
        #expect(LimbClock.baseFrequency(for: .reading) == 0.25)
        #expect(LimbClock.baseFrequency(for: .standing) == 0.2)
        #expect(LimbClock.baseFrequency(for: .resting) == 0.2)
        #expect(SceneRenderingConstants.Animation.minimumFrameInterval == 1.0 / 30)
    }

    @Test("相位落在 [0, 1)、一个周期后回到同一相位、非有限时刻给 0")
    func phaseRangeAndPeriod() {
        for seconds in [0.0, 812_345_678.9, -3_600.3, 1e15] {
            for posture in Posture.allCases {
                let phase = LimbClock.phase(at: Date(timeIntervalSinceReferenceDate: seconds), posture: posture, spirit: Self.go)
                #expect(phase >= 0 && phase < 1, "t = \(seconds) \(posture) 的相位 \(phase)")
            }
        }
        let t = Date(timeIntervalSinceReferenceDate: 1_000.25)
        let later = LimbClock.phase(at: t.addingTimeInterval(1), posture: .walking, spirit: Self.steady)
        #expect(isApproximatelyEqual(later, 0.25, tolerance: 1e-9))
        #expect(LimbClock.phase(at: Date(timeIntervalSinceReferenceDate: .infinity), posture: .walking, spirit: Self.steady) == 0)
    }
}
