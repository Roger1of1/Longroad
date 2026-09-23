import AgeEngine
import Foundation
import Ingestion
import Testing
@testable import AppCore

@Suite("设置页与首启引导的纯逻辑（规格 10.6 / 10.7 / 11.3 / 6.3）")
struct SettingsLogicTests {

    // MARK: - WHOOP 连接状态

    @Test("WHOOP 连接状态：无凭据 / 已存凭据 / 已连接 / 需要重新授权")
    func whoopConnectionStates() {
        typealias S = WhoopConnectionState
        #expect(S.resolve(hasClientID: false, hasTokens: false, sessionNeedsReauthorization: false, storeFlagNeedsReauthorization: false) == .notConfigured)
        #expect(S.resolve(hasClientID: false, hasTokens: false, sessionNeedsReauthorization: false, storeFlagNeedsReauthorization: true) == .notConfigured,
                "没有凭据时先要粘贴凭据，重新授权无从谈起")
        #expect(S.resolve(hasClientID: true, hasTokens: false, sessionNeedsReauthorization: false, storeFlagNeedsReauthorization: false) == .credentialsSaved)
        #expect(S.resolve(hasClientID: true, hasTokens: true, sessionNeedsReauthorization: false, storeFlagNeedsReauthorization: false) == .connected)
        // 刚重新授权成功、库里标志还没被下一次结算写回 false：令牌能用，按已连接。
        #expect(S.resolve(hasClientID: true, hasTokens: true, sessionNeedsReauthorization: false, storeFlagNeedsReauthorization: true) == .connected)
        // 刷新被拒：令牌已清（或 actor 已判失效），库里标志为真 → 需要重新授权。
        #expect(S.resolve(hasClientID: true, hasTokens: false, sessionNeedsReauthorization: false, storeFlagNeedsReauthorization: true) == .needsReauthorization)
        #expect(S.resolve(hasClientID: true, hasTokens: true, sessionNeedsReauthorization: true, storeFlagNeedsReauthorization: false) == .needsReauthorization)

        #expect(S.credentialsSaved.offersAuthorization && S.needsReauthorization.offersAuthorization)
        #expect(!S.connected.offersAuthorization && !S.notConfigured.offersAuthorization)
    }

    // MARK: - VO2 max 校准

    private static let now = Date(timeIntervalSince1970: 1_800_000_000)
    private static func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    @Test("填 VO2 max 校准值：偏置 = 校准值 − 填入当时的手表 60 日均值，经 AgeInputsBuilder 算好存进设置")
    func vo2CalibrationStoresOffset() throws {
        let samples: [(date: Date, value: Double)] = [(Self.daysAgo(70), 30), (Self.daysAgo(40), 44), (Self.daysAgo(10), 46)]
        let (settings, outcome) = ProfileSettingsEditor.applyingVO2Calibration(50, to: ProfileSettings(), samples: samples, now: Self.now)
        // 60 日窗内只有 44 与 46（70 天前那条在窗外）：均值 45 → 偏置 +5。
        #expect(settings.vo2MaxCalibration == 50)
        let offset = try #require(settings.vo2MaxCalibrationOffset)
        #expect(isApproximatelyEqual(offset, 5, tolerance: 1e-12))
        #expect(outcome == .saved(offset: offset))
        #expect(offset == AgeInputsBuilder.vo2MaxCalibrationOffset(calibration: 50, samples: samples, now: Self.now), "与年龄引擎同一个函数")
    }

    @Test("VO2 max 校准：手表无估计时只存校准值、之后第一次有估计补存偏置；清空与越界")
    func vo2CalibrationEdges() {
        let (withoutSamples, outcome) = ProfileSettingsEditor.applyingVO2Calibration(48, to: ProfileSettings(), samples: [], now: Self.now)
        #expect(outcome == .savedWithoutOffset)
        #expect(withoutSamples.vo2MaxCalibration == 48 && withoutSamples.vo2MaxCalibrationOffset == nil)

        // 之后手表有了估计：补存一次偏置。
        let later = Self.now.addingTimeInterval(7 * 86_400)
        let resolved = ProfileSettingsEditor.resolvingPendingVO2Offset(withoutSamples, samples: [(Self.now, 42)], now: later)
        #expect(resolved?.vo2MaxCalibrationOffset == 6)
        // 已有偏置：不再重算（均值变了也不动）。
        if let resolved {
            #expect(ProfileSettingsEditor.resolvingPendingVO2Offset(resolved, samples: [(later, 30)], now: later) == nil)
        }
        #expect(ProfileSettingsEditor.resolvingPendingVO2Offset(ProfileSettings(), samples: [(Self.now, 42)], now: later) == nil, "没填校准值不补")

        let (cleared, clearedOutcome) = ProfileSettingsEditor.applyingVO2Calibration(
            nil, to: ProfileSettings(vo2MaxCalibration: 50, vo2MaxCalibrationOffset: 5), samples: [], now: Self.now
        )
        #expect(clearedOutcome == .cleared)
        #expect(cleared.vo2MaxCalibration == nil && cleared.vo2MaxCalibrationOffset == nil)

        let original = ProfileSettings(vo2MaxCalibration: 50, vo2MaxCalibrationOffset: 5)
        let (unchanged, rejected) = ProfileSettingsEditor.applyingVO2Calibration(120, to: original, samples: [], now: Self.now)
        #expect(rejected == .outOfRange)
        #expect(unchanged == original)
        #expect(!AgeParameters.Metric.VO2Max.clampRange.contains(120))
    }

    @Test("睡眠 RHR 参照点：范围内存、nil 回到规格参照、越界拒绝")
    func sleepRHRReference() {
        #expect(ProfileSettingsEditor.applyingSleepRHRReference(58, to: ProfileSettings())?.sleepRHRReferenceOverride == 58)
        #expect(ProfileSettingsEditor.applyingSleepRHRReference(nil, to: ProfileSettings(sleepRHRReferenceOverride: 58))?.sleepRHRReferenceOverride == nil)
        #expect(ProfileSettingsEditor.applyingSleepRHRReference(20, to: ProfileSettings()) == nil)
        #expect(ProfileSettingsEditor.applyingSleepRHRReference(.nan, to: ProfileSettings(sleepRHRReferenceOverride: 58))?.sleepRHRReferenceOverride == nil)
    }

    // MARK: - 首启引导

    @Test("首启顺序固定：WHOOP → HealthKit → 档案 →（有 WHOOP 步数写入才提示）→ 通知 → 最后一屏")
    func onboardingOrder() {
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: true) == [.whoop, .health, .profile, .whoopWrites, .notifications, .finale])
        #expect(OnboardingFlow.steps(hasWhoopStepWrites: false) == [.whoop, .health, .profile, .notifications, .finale])
        #expect(OnboardingFlow.next(after: .finale, hasWhoopStepWrites: true) == nil)
        #expect(OnboardingFlow.first == .whoop)
    }
}
