import FocusSession
import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppCore

/// app 屏取参（规格 10.2 / 10.6）。阶段 6 Task 9（裁定 R-P6-6，美术接缝）起关键帧相位恒 0：肢体动画的时钟归渲染层
///（`SceneRendering.LimbClock`，黄金值测试在 `SceneRenderingTests`），屏幕只给语义参数。
@Suite("app 屏取参：相位恒 0、没有快照时的会话姿态（规格 10.2 / 10.6）")
struct SceneScreenFrameTests {

    private static let steady = SceneConstants.Scene.SpiritByTier.steady
    private static let go = SceneConstants.Scene.SpiritByTier.go

    private static func parameters(
        posture: Posture = .standing, spirit: Spirit = steady, keyframePhase: Double = 0, ageLine: String = "比实际 −3 岁 (35–39)"
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: 0.7, weather: .clear, body: .level, spirit: spirit,
            posture: posture, keyframePhase: keyframePhase, sketch: [], figureOpacity: 1, subtitle: "", ageLine: ageLine,
            sceneVersion: SceneEngine.version
        )
    }

    private static func snapshot(base: SceneParameters, generatedAt: Date, postureTimeline: [PostureInterval] = []) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: generatedAt, weatherTimeline: [], postureTimeline: postureTimeline,
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
    }

    @Test("相位恒 0：有快照（各姿态、各精神头、各时刻）与没有快照都给 0，其余字段与组件的时间线画面逐字段相同")
    func phaseIsAlwaysZero() {
        let start = Date(timeIntervalSinceReferenceDate: 10_000.25)
        let reading = PostureInterval(start: start, end: start.addingTimeInterval(2_400), posture: .reading, positionDelta: 0)
        for posture in Posture.allCases {
            for spirit in [Self.steady, Self.go] {
                // 基参数里带一个非零相位：屏幕也要把它清成 0（相位只归渲染器）。
                let snapshot = Self.snapshot(
                    base: Self.parameters(posture: posture, spirit: spirit, keyframePhase: 0.4), generatedAt: start, postureTimeline: [reading]
                )
                for offset in [-60.0, 0.5, 600.25, 3_000.75] {
                    let at = start.addingTimeInterval(offset)
                    let frame = SceneScreenFrame.parameters(snapshot: snapshot, at: at)
                    #expect(frame.keyframePhase == 0, "\(posture) t + \(offset)")
                    let timeline = SceneTimelineBuilder.parameters(at: at, snapshot: snapshot)
                    #expect(frame.posture == timeline.posture && frame.position == timeline.position && frame.weather == timeline.weather)
                    #expect(frame.subtitle == timeline.subtitle && frame.spirit == timeline.spirit && frame.body == timeline.body)
                }
            }
        }
        let session = FocusSessionMachine.start(kind: .reading, at: start, statusTier: nil, rhythm: Rhythm(readingMinutes: 40, walkingMinutes: 5), id: UUID())
        for offset in [0.0, 600.25, 42.0 * 60] {
            #expect(SceneScreenFrame.noDataParameters(at: start.addingTimeInterval(offset), session: session).keyframePhase == 0)
        }
        #expect(SceneScreenFrame.noDataParameters(at: start).keyframePhase == 0)
        #expect(SceneScreenFrame.noData.keyframePhase == 0)
    }

    @Test("LP4 Step C: the no-data frame carries the not-assessed reading (never \"steady\" in words), with or without a session; the frame keeps a snapshot's reading")
    func noDataIsNotAssessed() {
        let start = Date(timeIntervalSinceReferenceDate: 10_000.25)
        #expect(SceneScreenFrame.noData.spiritReading == .notAssessed)
        let session = FocusSessionMachine.start(kind: .reading, at: start, statusTier: nil, rhythm: Rhythm(readingMinutes: 40, walkingMinutes: 5), id: UUID())
        #expect(SceneScreenFrame.noDataParameters(at: start, session: session).spiritReading == .notAssessed)
        #expect(SceneScreenFrame.noDataParameters(at: start).spiritReading == .notAssessed)
        let reading = SpiritReading(source: .reported, band: .high, value: 4, observedAt: start, expiresAt: start.addingTimeInterval(3_600))
        let base = Self.parameters(posture: .walking, spirit: Self.go, keyframePhase: 0)
        let withReading = SceneParameters(
            slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition, weather: base.weather,
            body: base.body, spirit: base.spirit, posture: base.posture, keyframePhase: base.keyframePhase, sketch: base.sketch,
            figureOpacity: base.figureOpacity, subtitle: base.subtitle, ageLine: base.ageLine, sceneVersion: base.sceneVersion,
            spiritReading: reading, figureAge: .old, figureAgeCause: .strain, recovering: true,
            readout: DayReadout(night: NightHours(asleepHours: 5.8, usualHours: 7.6))
        )
        let frame = SceneScreenFrame.parameters(snapshot: Self.snapshot(base: withReading, generatedAt: start), at: start)
        #expect(frame.spiritReading == reading)
        #expect(frame.figureAge == .old && frame.figureAgeCause == .strain && frame.recovering, "the frame keeps what it does not set")
        #expect(frame.readout == withReading.readout && frame.readout?.night != nil)
        // And who he was last, on a picture without an age of today (SceneEngine 3.16.0).
        let waiting = SceneParameters(
            slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition, weather: base.weather,
            body: base.body, spirit: base.spirit, posture: base.posture, keyframePhase: base.keyframePhase, sketch: base.sketch,
            figureOpacity: base.figureOpacity, subtitle: base.subtitle, ageLine: base.ageLine, sceneVersion: base.sceneVersion,
            lastFigureAge: .old
        )
        #expect(SceneScreenFrame.parameters(snapshot: Self.snapshot(base: waiting, generatedAt: start), at: start).drawnFigureAge == .old)
    }

    @Test("帧取时间线在该时刻的姿态：会话读段内画翻书")
    func frameFollowsTimeline() {
        let start = Date(timeIntervalSinceReferenceDate: 10_000)
        let reading = PostureInterval(start: start, end: start.addingTimeInterval(2_400), posture: .reading, positionDelta: 0)
        let snapshot = Self.snapshot(base: Self.parameters(posture: .standing), generatedAt: start, postureTimeline: [reading])
        let frame = SceneScreenFrame.parameters(snapshot: snapshot, at: start.addingTimeInterval(600))
        #expect(frame.posture == .reading)
        #expect(frame.keyframePhase == 0)
    }

    // MARK: - 没有结算时开专注（库里没有场景快照）

    private static func session(_ kind: FocusKind, start: Date, rhythm: Rhythm = Rhythm(readingMinutes: 40, walkingMinutes: 5)) -> FocusSessionState {
        FocusSessionMachine.start(kind: kind, at: start, statusTier: nil, rhythm: rhythm, id: UUID())
    }

    @Test("没有快照但有进行中的读书会话：线稿态参数不变，姿态随会话段——读段坐着读书、走动段走")
    func noSnapshotReadingSessionPosture() {
        let start = Date(timeIntervalSinceReferenceDate: 20_000)
        let reading = Self.session(.reading, start: start)
        let inReading = SceneScreenFrame.noDataParameters(at: start.addingTimeInterval(10 * 60), session: reading)
        #expect(inReading.posture == .reading)
        #expect(inReading.sketch == SceneScreenFrame.noData.sketch)
        #expect(inReading.position == 0 && inReading.slopeTier == SceneScreenFrame.noData.slopeTier && inReading.weather == nil)
        #expect(inReading.ageLine.isEmpty && inReading.subtitle.isEmpty)

        let inWalking = SceneScreenFrame.noDataParameters(at: start.addingTimeInterval(42 * 60), session: reading)
        #expect(inWalking.posture == .walking)
        #expect(inWalking.position == 0, "没有阶梯就没有 Δu，线稿停在起点")
    }

    @Test("没有快照：运动会话跑；会话已结束、过了兜底或没有会话都站着")
    func noSnapshotOtherPostures() {
        let start = Date(timeIntervalSinceReferenceDate: 30_000)
        let exercise = Self.session(.exercise, start: start)
        #expect(SceneScreenFrame.noDataParameters(at: start.addingTimeInterval(600), session: exercise).posture == .running)

        var ended = Self.session(.reading, start: start)
        FocusSessionMachine.end(&ended, at: start.addingTimeInterval(900), reason: .user)
        #expect(SceneScreenFrame.noDataParameters(at: start.addingTimeInterval(901), session: ended).posture == .standing)
        #expect(SceneScreenFrame.noDataParameters(
            at: start.addingTimeInterval(FocusConstants.readingTimeout + 1), session: Self.session(.reading, start: start)
        ).posture == .standing)
        #expect(SceneScreenFrame.noDataParameters(at: start, session: nil) == SceneScreenFrame.noData)
    }
}
