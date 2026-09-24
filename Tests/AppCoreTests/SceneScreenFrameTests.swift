import FocusSession
import Foundation
import SceneEngine
import Testing
@testable import AppCore

@Suite("app 屏逐帧：关键帧相位、Reduce Motion、起身预演、年龄行（规格 10.2 / 10.6）")
struct SceneScreenFrameTests {

    private static let steady = SceneConstants.Scene.SpiritByTier.steady
    private static let go = SceneConstants.Scene.SpiritByTier.go

    private static func parameters(posture: Posture = .standing, spirit: Spirit = steady, ageLine: String = "比实际 −3 岁 (35–39)") -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: 0.7, weather: .clear, body: .level, spirit: spirit,
            posture: posture, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: ageLine,
            sceneVersion: SceneEngine.version
        )
    }

    private static func snapshot(base: SceneParameters, generatedAt: Date, postureTimeline: [PostureInterval] = []) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: generatedAt, weatherTimeline: [], postureTimeline: postureTimeline,
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
    }

    @Test("相位公式随步频倍率变化且 mod 1")
    func phaseFormula() {
        let t = Date(timeIntervalSinceReferenceDate: 1_000.25)
        // 走 1.0 Hz × Steady 1.00：1000.25 周 → 0.25。
        #expect(isApproximatelyEqual(KeyframeClock.phase(at: t, posture: .walking, spirit: Self.steady), 0.25, tolerance: 1e-9))
        // 步频倍率 Go 1.10：1100.275 周 → 0.275。
        #expect(isApproximatelyEqual(KeyframeClock.phase(at: t, posture: .walking, spirit: Self.go), 0.275, tolerance: 1e-9))
        // 跑 1.5 Hz：1500.375 周 → 0.375；翻书 0.25 Hz：250.0625 → 0.0625；呼吸 0.2 Hz：200.05 → 0.05。
        #expect(isApproximatelyEqual(KeyframeClock.phase(at: t, posture: .running, spirit: Self.steady), 0.375, tolerance: 1e-9))
        #expect(isApproximatelyEqual(KeyframeClock.phase(at: t, posture: .reading, spirit: Self.steady), 0.0625, tolerance: 1e-9))
        #expect(isApproximatelyEqual(KeyframeClock.phase(at: t, posture: .standing, spirit: Self.steady), 0.05, tolerance: 1e-9))
        #expect(isApproximatelyEqual(KeyframeClock.phase(at: t, posture: .resting, spirit: Self.steady), 0.05, tolerance: 1e-9))

        // 真实时刻（约 8 × 10⁸ 秒）与负时刻都落在 [0, 1)。
        for seconds in [0.0, 812_345_678.9, -3_600.3] {
            let phase = KeyframeClock.phase(at: Date(timeIntervalSinceReferenceDate: seconds), posture: .walking, spirit: Self.go)
            #expect(phase >= 0 && phase < 1, "t = \(seconds) 的相位 \(phase)")
        }
        // 一个周期之后回到同一相位（走 1 Hz、Steady：1 秒一周期）。
        let later = KeyframeClock.phase(at: t.addingTimeInterval(1), posture: .walking, spirit: Self.steady)
        #expect(isApproximatelyEqual(later, 0.25, tolerance: 1e-9))
    }

    @Test("基准频率按姿态：走 1.0、跑 1.5、翻书 0.25、站与歇 0.2 Hz（裁定）")
    func baseFrequencies() {
        #expect(KeyframeClock.baseFrequency(for: .walking) == 1.0)
        #expect(KeyframeClock.baseFrequency(for: .running) == 1.5)
        #expect(KeyframeClock.baseFrequency(for: .reading) == 0.25)
        #expect(KeyframeClock.baseFrequency(for: .standing) == 0.2)
        #expect(KeyframeClock.baseFrequency(for: .resting) == 0.2)
    }

    @Test("app 屏在 Reduce Motion 下不动画：相位固定 0，与组件同一帧")
    func reduceMotionFreezesPhase() {
        #expect(SceneScreenFrame.animatesLimbs(reduceMotion: false))
        #expect(!SceneScreenFrame.animatesLimbs(reduceMotion: true))

        let at = Date(timeIntervalSinceReferenceDate: 1_000.25)
        let snapshot = Self.snapshot(base: Self.parameters(posture: .walking), generatedAt: at.addingTimeInterval(-60))
        let still = SceneScreenFrame.parameters(
            snapshot: snapshot, at: at, animatesLimbs: SceneScreenFrame.animatesLimbs(reduceMotion: true), pendingReadingStart: false
        )
        #expect(still.keyframePhase == 0)
        #expect(still == SceneTimelineBuilder.parameters(at: at, snapshot: snapshot), "动画关时与组件的时间线画面逐字段相同")

        let moving = SceneScreenFrame.parameters(snapshot: snapshot, at: at, animatesLimbs: true, pendingReadingStart: false)
        #expect(isApproximatelyEqual(moving.keyframePhase, 0.25, tolerance: 1e-9))
        #expect(moving.posture == .walking && moving.position == still.position, "相位之外的字段不动")
    }

    @Test("帧取时间线在该时刻的姿态：会话读段内画翻书")
    func frameFollowsTimeline() {
        let start = Date(timeIntervalSinceReferenceDate: 10_000)
        let reading = PostureInterval(start: start, end: start.addingTimeInterval(2_400), posture: .reading, positionDelta: 0)
        let snapshot = Self.snapshot(base: Self.parameters(posture: .standing), generatedAt: start, postureTimeline: [reading])
        let frame = SceneScreenFrame.parameters(snapshot: snapshot, at: start.addingTimeInterval(600), animatesLimbs: true, pendingReadingStart: false)
        #expect(frame.posture == .reading)
        #expect(isApproximatelyEqual(frame.keyframePhase, KeyframeClock.phase(at: start.addingTimeInterval(600), posture: .reading, spirit: Self.steady), tolerance: 1e-12))
    }

    @Test("待开始读书的 1.5 秒：小人起身走（姿态换走路），其余不变")
    func pendingStartShowsWalking() {
        let at = Date(timeIntervalSinceReferenceDate: 5_000)
        let snapshot = Self.snapshot(base: Self.parameters(posture: .standing), generatedAt: at)
        let frame = SceneScreenFrame.parameters(snapshot: snapshot, at: at, animatesLimbs: false, pendingReadingStart: true)
        #expect(frame.posture == .walking)
        #expect(frame.slopeTier == .gentle && frame.position == 0.4 && frame.weather == .clear)
    }

    // MARK: - 没有结算时开专注（库里没有场景快照）

    private static func session(_ kind: FocusKind, start: Date, rhythm: Rhythm = Rhythm(readingMinutes: 40, walkingMinutes: 5)) -> FocusSessionState {
        FocusSessionMachine.start(kind: kind, at: start, statusTier: nil, rhythm: rhythm, id: UUID())
    }

    @Test("没有快照但有进行中的读书会话：线稿态参数不变，姿态随会话段——读段坐着读书、走动段走")
    func noSnapshotReadingSessionPosture() {
        let start = Date(timeIntervalSinceReferenceDate: 20_000)
        let reading = Self.session(.reading, start: start)
        let inReading = SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(10 * 60), animatesLimbs: false, session: reading, pendingReadingStart: false
        )
        #expect(inReading.posture == .reading)
        #expect(inReading.sketch == SceneScreenFrame.noData.sketch)
        #expect(inReading.position == 0 && inReading.slopeTier == SceneScreenFrame.noData.slopeTier && inReading.weather == nil)
        #expect(inReading.ageLine.isEmpty && inReading.subtitle.isEmpty)

        let inWalking = SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(42 * 60), animatesLimbs: false, session: reading, pendingReadingStart: false
        )
        #expect(inWalking.posture == .walking)
        #expect(inWalking.position == 0, "没有阶梯就没有 Δu，线稿停在起点")

        let animated = SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(10 * 60), animatesLimbs: true, session: reading, pendingReadingStart: false
        )
        #expect(isApproximatelyEqual(
            animated.keyframePhase,
            KeyframeClock.phase(at: start.addingTimeInterval(10 * 60), posture: .reading, spirit: SceneScreenFrame.noData.spirit),
            tolerance: 1e-12
        ), "肢体动画按会话姿态的节拍（翻书），不是站着的呼吸")
    }

    @Test("没有快照：运动会话跑；会话已结束、过了兜底或没有会话都站着；待开始读书的 1.5 秒起身走")
    func noSnapshotOtherPostures() {
        let start = Date(timeIntervalSinceReferenceDate: 30_000)
        let exercise = Self.session(.exercise, start: start)
        #expect(SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(600), animatesLimbs: false, session: exercise, pendingReadingStart: false
        ).posture == .running)

        var ended = Self.session(.reading, start: start)
        FocusSessionMachine.end(&ended, at: start.addingTimeInterval(900), reason: .user)
        #expect(SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(901), animatesLimbs: false, session: ended, pendingReadingStart: false
        ).posture == .standing)
        #expect(SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(FocusConstants.readingTimeout + 1), animatesLimbs: false,
            session: Self.session(.reading, start: start), pendingReadingStart: false
        ).posture == .standing)
        #expect(SceneScreenFrame.noDataParameters(
            at: start, animatesLimbs: false, session: nil, pendingReadingStart: false
        ) == SceneScreenFrame.noData)
        #expect(SceneScreenFrame.noDataParameters(
            at: start, animatesLimbs: false, session: nil, pendingReadingStart: true
        ).posture == .walking)
    }

    @Test("年龄行：3 秒窗内显示；设置隐藏、无文案、过窗都不显示")
    func ageLineVisibility() {
        let tapped = Date(timeIntervalSinceReferenceDate: 7_000)
        let until = tapped.addingTimeInterval(SceneConstants.Scene.ageLineDuration)
        let text = "比实际 −3 岁 (35–39)"
        #expect(SceneScreenFrame.showsAgeLine(visibleUntil: until, at: tapped, hidden: false, text: text))
        #expect(SceneScreenFrame.showsAgeLine(visibleUntil: until, at: tapped.addingTimeInterval(2.9), hidden: false, text: text))
        #expect(!SceneScreenFrame.showsAgeLine(visibleUntil: until, at: tapped.addingTimeInterval(3), hidden: false, text: text))
        #expect(!SceneScreenFrame.showsAgeLine(visibleUntil: until, at: tapped, hidden: true, text: text))
        #expect(!SceneScreenFrame.showsAgeLine(visibleUntil: until, at: tapped, hidden: false, text: ""))
        #expect(!SceneScreenFrame.showsAgeLine(visibleUntil: nil, at: tapped, hidden: false, text: text))
    }
}
