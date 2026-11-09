import FigureRig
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

    @Test("the device's reading: the thermal state by its system raw value, one this build does not know as serious; the display link's rate")
    func reading() {
        #expect(SceneEnergy.Thermal.allCases.map { SceneEnergy.Thermal(systemState: $0.rawValue) } == SceneEnergy.Thermal.allCases)
        #expect(SceneEnergy.Thermal(systemState: 3) == .critical, "ProcessInfo.ThermalState.critical")
        #expect(SceneEnergy.Thermal(systemState: 4) == .serious && SceneEnergy.Thermal(systemState: -1) == .serious)
        #expect(SceneEnergy(lowPowerMode: true, systemThermalState: 0) == SceneEnergy(lowPowerMode: true, thermal: .nominal))
        #expect(FigurePlayback.FrameRate.every(SceneEnergy.FrameRate.full.minimumInterval) == .exactly(30))
        #expect(FigurePlayback.FrameRate.every(SceneEnergy.FrameRate.reduced.minimumInterval) == .exactly(15))
        #expect(FigurePlayback.FrameRate.every(SceneEnergy.FrameRate.still.minimumInterval) == nil)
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
