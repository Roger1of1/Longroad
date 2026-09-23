import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 两处校准记忆化（审查第二波 A 组）与不记忆化逐位相同：
/// - `CalibrationMemo`：跨运行的 AR(1) 校准结果备忘，键 = 五个配置分量 + 引擎版本 + 裁剪后 φ 的比特；
/// - `EngineRunContext` 的校准残差备忘：运行内每天的 RHR 基线 z 只算一次，改标按依赖足迹作废。
@Suite("校准备忘：命中即上次结果、键的任一分量变化不命中；运行内残差备忘与从头重算逐位相同")
struct CalibrationMemoTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_922
    private let simulations = 300

    /// 200 天：R1 饮酒夜（60、110、170，次夜确认改标 EXOGENOUS）与两个 R3 疫苗样簇（80–81、150–151，第 3 夜回带
    /// 事后改标 TRANSIENT_IMMUNE）；第 55 天首次校准，此后每 28–30 天重校准。
    private func relabelledRows() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 200, seed: 41)
        for night in [60, 110, 170] {
            rows = SyntheticRows.injectingDrinkingNight(rows, at: night)
        }
        for night in [80, 81, 150, 151] {
            rows = SyntheticRows.injectingIllnessNight(rows, at: night)
        }
        return rows
    }

    // MARK: - CalibrationMemo 跨运行

    @Test("同一输入两次 replay：第二次全部命中（备忘不增不改）且快照与逐日输出逐位相同；与不带备忘的重放也相同")
    func secondReplayHitsEveryCalibration() throws {
        let rows = relabelledRows()
        var memo = CalibrationMemo()
        let first = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, memo: &memo)
        let recorded = memo
        #expect(recorded.count >= 4)
        #expect(first.snapshot.relabels.values.contains(.exogenous))
        #expect(first.snapshot.relabels.values.contains(.transientImmune))

        let second = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, memo: &memo)
        #expect(second.snapshot == first.snapshot)
        #expect(second.outputs == first.outputs)
        #expect(memo == recorded)                     // 没有一次未命中（未命中会记新条目）

        let plain = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
        #expect(plain.snapshot == first.snapshot)
        #expect(plain.outputs == first.outputs)
    }

    @Test("命中确实取的是备忘：把备忘里每条结果的阈值换成 7.25，重放中每一次校准都拿到 7.25，且备忘不增不改")
    func poisonedMemoProvesCalibrationsAreServedFromMemo() throws {
        let rows = relabelledRows()
        var memo = CalibrationMemo()
        _ = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations, memo: &memo)
        let configuration = try #require(memo.configuration)
        var poisoned = CalibrationMemo()
        for result in memo.results.values {
            poisoned.record(
                ARCalibrationResult(phi: result.phi, threshold: 7.25, achievedARL0: 1, simulations: result.simulations),
                configuration: configuration
            )
        }
        let before = poisoned

        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        var calibrationDays: [Int] = []
        for t in rows.indices {
            let previous = snapshot.lastCalibrationDay
            _ = EngineRunner.advance(&snapshot, rows: rows, at: t, memo: &poisoned)
            if snapshot.lastCalibrationDay != previous {
                calibrationDays.append(t)
                #expect(snapshot.calibration?.threshold == 7.25, "第 \(t) 天")
                #expect(snapshot.cusum.threshold == 7.25, "第 \(t) 天")
            }
        }
        #expect(calibrationDays.count == memo.count)
        #expect(poisoned == before)
    }

    @Test("键的任一分量变化都不命中：种子、条数、路径长度、k、目标 ARL0（按比特）、引擎版本、φ 的比特；φ 裁剪后相同则命中")
    func anyKeyComponentChangeMisses() {
        let base = (phi: 0.3, targetARL0: 120.0, k: 0.5, simulations: 200, maxLength: 480, seed: UInt64(7))
        let configuration = CalibrationMemo.Configuration(
            seed: base.seed, simulations: base.simulations, maxLength: base.maxLength, k: base.k, targetARL0: base.targetARL0
        )
        let poison = ARCalibrationResult(phi: base.phi, threshold: 19.5, achievedARL0: 1, simulations: base.simulations)
        var memo = CalibrationMemo()
        memo.record(poison, configuration: configuration)

        // 同一键：命中
        var same = memo
        #expect(ARCalibrator.calibrate(
            phi: base.phi, targetARL0: base.targetARL0, k: base.k, simulations: base.simulations,
            maxLength: base.maxLength, seed: base.seed, memo: &same
        ) == poison)

        typealias Variant = (label: String, phi: Double, targetARL0: Double, k: Double, simulations: Int, maxLength: Int, seed: UInt64)
        let variants: [Variant] = [
            ("种子", base.phi, base.targetARL0, base.k, base.simulations, base.maxLength, base.seed + 1),
            ("条数", base.phi, base.targetARL0, base.k, base.simulations + 1, base.maxLength, base.seed),
            ("路径长度", base.phi, base.targetARL0, base.k, base.simulations, base.maxLength + 1, base.seed),
            ("k", base.phi, base.targetARL0, base.k.nextUp, base.simulations, base.maxLength, base.seed),
            ("目标 ARL0", base.phi, base.targetARL0.nextUp, base.k, base.simulations, base.maxLength, base.seed),
            ("φ", base.phi.nextUp, base.targetARL0, base.k, base.simulations, base.maxLength, base.seed),
        ]
        // 引擎版本：同样五个输入、同一 φ，但备忘是别的版本算的（升级后从持久化读回）——不命中，照常模拟，旧条目整体作废。
        var otherVersion = CalibrationMemo()
        otherVersion.record(poison, configuration: CalibrationMemo.Configuration(
            seed: base.seed, simulations: base.simulations, maxLength: base.maxLength, k: base.k,
            targetARL0: base.targetARL0, engineVersion: "0.0.0-older"
        ))
        let afterUpgrade = ARCalibrator.calibrate(
            phi: base.phi, targetARL0: base.targetARL0, k: base.k, simulations: base.simulations,
            maxLength: base.maxLength, seed: base.seed, memo: &otherVersion
        )
        #expect(afterUpgrade != poison)
        #expect(afterUpgrade == ARCalibrator.calibrate(
            phi: base.phi, targetARL0: base.targetARL0, k: base.k, simulations: base.simulations,
            maxLength: base.maxLength, seed: base.seed
        ))
        #expect(otherVersion.count == 1)
        #expect(otherVersion.configuration?.engineVersion == ModelEngine.version)

        for variant in variants {
            var copy = memo
            let result = ARCalibrator.calibrate(
                phi: variant.phi, targetARL0: variant.targetARL0, k: variant.k, simulations: variant.simulations,
                maxLength: variant.maxLength, seed: variant.seed, memo: &copy
            )
            let fresh = ARCalibrator.calibrate(
                phi: variant.phi, targetARL0: variant.targetARL0, k: variant.k, simulations: variant.simulations,
                maxLength: variant.maxLength, seed: variant.seed
            )
            #expect(result == fresh, Comment(rawValue: variant.label))
            #expect(result != poison, Comment(rawValue: variant.label))
            // 配置变了：旧条目整体作废，只剩这一条；只有 φ 变：两条并存
            #expect(copy.count == (variant.label == "φ" ? 2 : 1), Comment(rawValue: variant.label))
        }

        // 裁剪后相同的 φ 共用一条：2.0 与 0.95 都裁到 0.95；NaN 与 0 都按 0
        var clamped = CalibrationMemo()
        let atBound = ARCalibrator.calibrate(
            phi: 2.0, targetARL0: base.targetARL0, k: base.k, simulations: base.simulations,
            maxLength: base.maxLength, seed: base.seed, memo: &clamped
        )
        let poisonAtBound = ARCalibrationResult(phi: atBound.phi, threshold: 18.5, achievedARL0: 1, simulations: base.simulations)
        clamped.record(poisonAtBound, configuration: configuration)
        #expect(ARCalibrator.calibrate(
            phi: EngineParameters.Calibration.phiBound, targetARL0: base.targetARL0, k: base.k,
            simulations: base.simulations, maxLength: base.maxLength, seed: base.seed, memo: &clamped
        ) == poisonAtBound)
        _ = ARCalibrator.calibrate(
            phi: .nan, targetARL0: base.targetARL0, k: base.k, simulations: base.simulations,
            maxLength: base.maxLength, seed: base.seed, memo: &clamped
        )
        let countAfterNaN = clamped.count
        _ = ARCalibrator.calibrate(
            phi: 0, targetARL0: base.targetARL0, k: base.k, simulations: base.simulations,
            maxLength: base.maxLength, seed: base.seed, memo: &clamped
        )
        #expect(clamped.count == countAfterNaN)
    }

    @Test("Codable 往返：配置与全部条目保留（==），结果按 φ 比特升序编码，同一备忘编出同一串字节；空备忘也能往返")
    func codableRoundTrip() throws {
        var memo = CalibrationMemo()
        let configuration = CalibrationMemo.Configuration(seed: 3, simulations: 100, maxLength: 480, k: 0.5, targetARL0: 120)
        for phi in [0.41, -0.2, 0.0, 0.93] {
            memo.record(
                ARCalibrationResult(phi: phi, threshold: 4 + phi, achievedARL0: 119.5, simulations: 100),
                configuration: configuration
            )
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(memo)
        #expect(try JSONDecoder().decode(CalibrationMemo.self, from: data) == memo)
        #expect(try encoder.encode(JSONDecoder().decode(CalibrationMemo.self, from: data)) == data)

        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let results = try #require(json["results"] as? [[String: Any]])
        let phis = results.compactMap { $0["phi"] as? Double }
        #expect(phis.map(\.bitPattern) == phis.map(\.bitPattern).sorted())

        let empty = try JSONDecoder().decode(CalibrationMemo.self, from: encoder.encode(CalibrationMemo()))
        #expect(empty == CalibrationMemo())
        #expect(empty.configuration == nil)
    }

    // MARK: - 运行内校准残差备忘

    @Test("含多次 R1 / R3 改标的 200 天：整段重放（残差备忘跨天复用）== 逐日单独 advance（每天新建 context、残差从 0 重算）")
    func residualMemoMatchesRecomputeUnderRelabels() {
        let rows = relabelledRows()
        let full = EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
        var snapshot = EngineSnapshot.initial(profile: profile, seed: seed, calibrationSimulations: simulations)
        var outputs: [DailyEngineOutput] = []
        for t in rows.indices {
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t))
        }
        #expect(snapshot == full.snapshot)
        #expect(outputs == full.outputs)
        #expect(full.snapshot.relabels.count >= 6)
        #expect((full.snapshot.lastCalibrationDay ?? 0) > 150)
    }

    @Test("改标作废的依赖足迹：relabels[d] 变了删掉 s ∈ [d, d + 49] 的备忘（黄体期分层窗最远看到 s − 49），其余保留")
    func invalidationCoversLutealFootprint() {
        var context = EngineRunContext(profile: profile)
        var computed: [Int] = []
        for s in 0..<200 {
            _ = context.calibrationZ(at: s) { computed.append(s); return Double(s) }
        }
        #expect(computed == Array(0..<200))
        context.invalidateCalibrationZ(affectedBy: 100)
        computed.removeAll()
        for s in 0..<200 {
            let value = context.calibrationZ(at: s) { computed.append(s); return -Double(s) }
            #expect(value == ((100...149).contains(s) ? -Double(s) : Double(s)), "s = \(s)")
        }
        #expect(computed == Array(100...149))
        // nil 也是结果：记下后不再重算
        computed.removeAll()
        _ = context.calibrationZ(at: 500) { computed.append(500); return nil }
        _ = context.calibrationZ(at: 500) { computed.append(500); return 1 }
        #expect(computed == [500])
    }
}
