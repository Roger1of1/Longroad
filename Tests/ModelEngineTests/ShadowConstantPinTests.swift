import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// Engines review E7 (8 November 2026): the shadows' constants that point at production constants, pinned against literals. RD-1,
/// RD-2 and CY-1 each carry a method version that says "bump with any change", but several of their constants are aliases of
/// production ones (the band's, the lagged baseline's, the confirmation layer's φ shrinkage, the menstrual statistics) or read them
/// directly. A production change to one of them (a new label in `Baseline.excludedLabels`, a new SWC floor) would change the
/// shadow's records under the same method string, and lr-inspect sections 12, 15 and 16 and EV-4's scoring would mix two methods.
/// A failure here means: the production constant moved, so bump the named method (and record it in CHANGELOG), then update the pin.
@Suite("Shadow constants that alias production constants are pinned (a failure means: bump the shadow's method version)")
struct ShadowConstantPinTests {

    static let rd1 = "bump SWCBandUncertainty.method (\(SWCBandUncertainty.method))"
    static let rd2 = "bump LevelShiftShadow.method (\(LevelShiftShadow.method))"
    static let cy1 = "bump TemperatureOvulationShadow.version (\(TemperatureOvulationShadow.version))"

    @Test("The methods these pins belong to")
    func methods() {
        #expect(SWCBandUncertainty.method == "rd1-band-uncertainty 1.0.0")
        #expect(LevelShiftShadow.method == "rd2-level-shift 1.0.0")
        #expect(TemperatureOvulationShadow.version == "cy1-temperature-ovulation-shadow 1.0.0")
    }

    @Test("RD-1: the φ shrinkage (the confirmation layer's) and the band constants its windows and half-width read")
    func rd1BandUncertainty() {
        typealias U = EngineParameters.SWCUncertainty
        typealias SWC = EngineParameters.SWC
        // Aliases of `EngineParameters.AcuteScale` (the adjacent-pair estimator's shrinkage).
        #expect(U.phiShrinkTarget == 0.4, "\(Self.rd1)")
        #expect(U.phiPriorPairs == 30, "\(Self.rd1)")
        #expect(U.phiMinimumPairs == 10, "\(Self.rd1)")
        #expect(U.phiBounds == 0...0.8, "\(Self.rd1)")
        // The band RD-1 rebuilds bit for bit (`SWCBand.uncertaintyWindows`, `halfWidthLowerBound`, `rollingWindow`,
        // `rollingMinimumValidNights`, `eligibleValue`) and the half-width its probabilities are taken against.
        #expect(SWC.sdMultiplier == 0.5, "\(Self.rd1)")
        #expect(SWC.minimumHalfWidth == 0.06, "\(Self.rd1)")
        #expect(SWC.sdnnMinimumHalfWidth == 0.20, "\(Self.rd1)")
        #expect(SWC.recomputeWindowCycles == 28, "\(Self.rd1)")
        #expect(SWC.baselineMinimumValidNights == 14, "\(Self.rd1)")
        #expect(SWC.rollingWindowCycles == 7, "\(Self.rd1)")
        #expect(SWC.rollingMinimumValidNights == 3, "\(Self.rd1)")
        #expect(SWC.earlyRollingMinimumValidNights == 5, "\(Self.rd1)")
        #expect(SWC.earlyPhaseCycles == 56, "\(Self.rd1)")
        #expect(SWC.excludedLabels == [.exogenous, .travel, .transientImmune, .altitude, .feelingUnwell], "\(Self.rd1)")
        #expect(SWCBand.hardwareChangeLookbackDays == 28, "\(Self.rd1)")
        // The sustained position's hysteresis (`SustainedBandSettings.production`).
        #expect(SustainedBandSettings.production.marginHalfWidths == 0.1, "\(Self.rd1)")
        #expect(SustainedBandSettings.production.requiredEvaluableDays == 1, "\(Self.rd1)")
    }

    @Test("RD-2: the declared settings that alias the band, the long-term layer, cold start and the baseline, and the MAD scale")
    func rd2LevelShift() {
        typealias L = EngineParameters.LevelShift
        #expect(L.warmUpNights == 28, "\(Self.rd2): SWC.establishmentWindowCycles moved")
        #expect(L.rmssdScaleFloor == 0.06, "\(Self.rd2): SWC.minimumHalfWidth moved")
        #expect(L.sdnnScaleFloor == 0.20, "\(Self.rd2): SWC.sdnnMinimumHalfWidth moved")
        #expect(L.maximumChangeAge == 56, "\(Self.rd2): LongTerm.cumulativeWindowDays moved")
        #expect(L.referenceWindowRows == 28, "\(Self.rd2): SWC.recomputeWindowCycles moved")
        #expect(L.referenceMinimumNights == 14, "\(Self.rd2): SWC.baselineMinimumValidNights moved")
        #expect(L.minimumShiftInSDs == 0.5, "\(Self.rd2): SWC.sdMultiplier moved")
        #expect(L.restartAfterRowsWithoutData == 60, "\(Self.rd2): ColdStart.coldStartResetMissingDays moved")
        #expect(
            L.skippedLabels == [.exogenous, .transientImmune, .travel, .altitude, .feelingUnwell, .luteal],
            "\(Self.rd2): Baseline.excludedLabels moved"
        )
        // `LevelShiftShadow` scales the MAD with the baseline's constant.
        #expect(EngineParameters.Baseline.madToSigma == 1.4826, "\(Self.rd2)")
    }

    @Test("CY-1: the baseline's excluded labels and the menstrual statistics behind the expected cycle length")
    func cy1TemperatureOvulation() {
        typealias M = EngineParameters.Menstrual
        // `TemperatureOvulationShadow+Cycles`: the nights the detector reads are those the baseline would use.
        #expect(
            EngineParameters.Baseline.excludedLabels == [.exogenous, .transientImmune, .travel, .altitude, .feelingUnwell],
            "\(Self.cy1)"
        )
        // `expectedLength(before:cycle:)`, as `CycleModel`'s anchored rule computes it.
        #expect(M.loggedCycleLengthRange == 20...45, "\(Self.cy1)")
        #expect(M.recentCyclesForStatistics == 6, "\(Self.cy1)")
        #expect(M.minimumLoggedCycles == 3, "\(Self.cy1)")
        // Named in the type's comments as the sources of two design values (the constants themselves are literals).
        #expect(M.lutealWindowNights == 13, "\(Self.cy1)")
        #expect(M.offsetRecentCycles == 6, "\(Self.cy1)")
    }
}
