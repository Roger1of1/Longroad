import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// 身体年龄可关闭（阶段 7 Task 7，SceneEngine 3.4.0，裁定 R-P7-33）：关了体型锁持平、不画年龄的线稿、不透明度全实、年龄行空；
/// 没关的人与 3.3.0 只差拐杖阈值。
@Suite("场景：关闭身体年龄与拐杖阈值")
struct BodyAgeOptOutTests {

    @Test("关闭：lockedBody 为真、figureSketch 为假（压过「校准中」）、体型持平、不透明度 1、年龄行空")
    func optOutLocksBodyWithoutSketch() {
        for calibrating in [false, true] {
            let facts = SceneFixtures.facts(isAgeCalibrating: calibrating, ageHalfWidth: 3.0, bodyAgeOptOut: true)
            let parameters = SceneComposer.compose(SceneFixtures.inputs(facts: facts, body: SceneFixtures.bodyState(delta: 6)))
            #expect(parameters.sketch.contains(.lockedBody))
            #expect(!parameters.sketch.contains(.figureSketch), "校准中 \(calibrating)")
            #expect(parameters.body == .level)
            #expect(parameters.figureOpacity == 1)
            #expect(parameters.ageLine.isEmpty)
        }
        // 3.10.0: low wear yesterday with steps today draws the figure in color; a day with none of today's data is still the
        // sketch (another axis, independent of the opt-out).
        let unworn = SceneFixtures.facts(watchWornYesterday: false, bodyAgeOptOut: true)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: unworn)).sketch == [.lockedBody])
        let empty = SceneFixtures.facts(isScored: false, hasSleepRecord: false, bodyAgeOptOut: true)
        #expect(SceneComposer.compose(SceneFixtures.inputs(facts: empty, stepsNow: nil)).sketch.contains([.figureSketch, .lockedBody]))
    }

    @Test("关闭再打开：体型状态一直在推进，打开后照常画（关着时不丢历史）")
    func reopeningRestoresBody() {
        let body = SceneFixtures.bodyState(delta: 6)
        let closed = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(bodyAgeOptOut: true), body: body))
        let reopened = SceneComposer.compose(SceneFixtures.inputs(facts: SceneFixtures.facts(), body: body))
        #expect(closed.body == .level)
        #expect(reopened.body == BodyShapeSmoother.shape(for: body, isCalibrating: false))
        #expect(reopened.body.usesCane)
        #expect(reopened.ageLine == SceneFixtures.facts().ageLine)
    }

    @Test("SceneEngine 3.4.0 在平滑 Δ 不落在 [4, 5) 的输入上与 3.3.0 的画面逐位相同（只差 sceneVersion）")
    func unchangedOutsideTheNewCaneBand() {
        #expect(
            SceneEngine.version.compare("3.4.0", options: .numeric) != .orderedAscending,
            "3.5.0（阶段 7 Task 26）只改精神预报，体型不变; 3.10.0 changes only the sketch flags"
        )
        for delta in [-6.0, -3, 0, 3.9, 5, 7] {
            let body = SceneFixtures.bodyState(delta: delta)
            // 3.3.0 的拐杖：≥ 4 拄杖（首次周更，无滞回记忆）。3.4.0：≥ 5。两者在 [4, 5) 之外一致。
            let legacyCane = delta >= 4
            #expect(body.caneOn == legacyCane, "Δ \(delta)")
            let parameters = SceneComposer.compose(SceneFixtures.inputs(body: body))
            #expect(parameters.body == BodyShapeSmoother.interpolatedShape(delta: delta, usesCane: legacyCane))
        }
        // 编码：没关的事实位与 3.3.0 同一组键（关闭标志 false 不写）。
        let encoded = String(decoding: (try? JSONEncoder().encode(SceneFixtures.facts())) ?? Data(), as: UTF8.self)
        #expect(!encoded.contains("bodyAgeOptOut"))
        let legacyJSON = Data(#"{"isProvisional":false,"isScored":true,"hasSleepRecord":true,"watchWornYesterday":true,"isAgeCalibrating":false,"ageHalfWidth":1.5,"ageLine":"x","isTravel":false}"#.utf8)
        #expect((try? JSONDecoder().decode(SettlementFacts.self, from: legacyJSON))?.bodyAgeOptOut == false)
    }
}
