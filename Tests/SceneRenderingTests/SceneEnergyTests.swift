import Foundation
import Testing
@testable import SceneRendering

/// The power and heat policy (`SceneEnergy`): Roger's cap when there is nothing to save, half of it under Low Power Mode or
/// when seriously hot, the still when critically hot; the context turns the animation off for the still as Reduce Motion does.
/// tools/figure-rig/app-probe (`check`) runs the policy's table off the Mac.
@Suite("Scene energy")
struct SceneEnergyTests {

    @Test("the table: every Low Power Mode and thermal state")
    func table() {
        for lowPower in [false, true] {
            for thermal in SceneEnergy.Thermal.allCases {
                let rate: SceneEnergy.FrameRate = SceneEnergy(lowPowerMode: lowPower, thermal: thermal).frameRate
                let expected: SceneEnergy.FrameRate = thermal == .critical ? .still : (lowPower || thermal == .serious ? .reduced : .full)
                #expect(rate == expected, "low power \(lowPower), \(thermal)")
            }
        }
        #expect(SceneEnergy.normal.frameRate == .full)
    }

    @Test("the intervals: Roger's cap, twice it, none for the still")
    func intervals() {
        #expect(SceneEnergy.FrameRate.full.minimumInterval == SceneRenderingConstants.Animation.minimumFrameInterval)
        #expect(SceneEnergy.FrameRate.full.minimumInterval == 1.0 / 30)
        #expect(SceneEnergy.FrameRate.reduced.minimumInterval == 2.0 / 30)
        #expect(SceneEnergy.FrameRate.still.minimumInterval == nil)
        #expect(SceneEnergy.FrameRate.allCases.filter(\.animates) == [.full, .reduced])
    }

    @Test("critically hot, the app screen draws the still, as under Reduce Motion; the reduced rate keeps the animation")
    func context() {
        let app = SceneRenderContext.appScreen()
        #expect(app.resolved(reduceMotion: false).animatesLimbs)
        #expect(app.resolved(reduceMotion: false, energy: SceneEnergy(lowPowerMode: true)).animatesLimbs)
        #expect(app.resolved(reduceMotion: false, energy: SceneEnergy(thermal: .serious)).animatesLimbs)
        #expect(!app.resolved(reduceMotion: false, energy: SceneEnergy(thermal: .critical)).animatesLimbs)
        #expect(!app.resolved(reduceMotion: true, energy: .normal).animatesLimbs)
        let widget = SceneRenderContext.widget(.systemSmall)
        #expect(widget.resolved(reduceMotion: false, energy: SceneEnergy(thermal: .critical)) == widget)
    }
}
