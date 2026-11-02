import Foundation
import ModelEngine

/// An unlabelled step in the readings the engine's rows carry (RD-2's replay evaluation, `LevelShiftEvaluation`): from life-plan
/// night `startNight` on, `rhr` bpm is added to every row's sleeping RHR and `hrv` to its ln RMSSD and ln SDNN. It models a reading
/// that moved while nothing was labelled (a new Watch of the same model, an aggregation change, a medication, a lasting change in
/// fitness): other channels, labels, wear and every random stream stay as they were. Applied before labelling, so the run is the
/// production engine on the shifted rows (`UserReplay.run(…, readingShift:)`).
public struct ReadingShift: Sendable, Equatable {
    public let startNight: Int
    public let rhr: Double
    public let hrv: Double

    public init(startNight: Int, rhr: Double, hrv: Double) {
        self.startNight = startNight
        self.rhr = rhr
        self.hrv = hrv
    }

    /// `rows` with the step applied; `nights[t]` is row t's life-plan night (`UserReplay.nights`).
    func applied(to rows: [FeatureRow], nights: [Int]) -> [FeatureRow] {
        zip(rows, nights).map { row, night in
            night >= startNight ? row.shiftingReadings(rhr: rhr, hrv: hrv) : row
        }
    }
}

extension FeatureRow {
    /// The row with `rhr` added to its sleeping RHR and `hrv` to its ln RMSSD and ln SDNN; every other field the same.
    func shiftingReadings(rhr: Double, hrv: Double) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD.map { $0 + hrv }, sleepRHR: sleepRHR.map { $0 + rhr }, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN.map { $0 + hrv },
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }
}

/// RD-2's six injected steps (design note docs/plans/2026-11-02-rd2-changepoint-shadow.md, "The replay evaluation"), declared
/// before any run.
public enum LevelShiftInjection: String, Sendable, CaseIterable, Comparable {
    /// ln HRV −0.20 (about −18%): a new Watch or an aggregation change.
    case hrvDown20
    /// ln HRV −0.10 (about −10%).
    case hrvDown10
    /// ln HRV +0.20 (about +22%).
    case hrvUp20
    /// Sleeping RHR −3 bpm: a sustained fall from training.
    case rhrDown3
    /// Sleeping RHR −2 bpm: the long-term layer's MCID.
    case rhrDown2
    /// Sleeping RHR +3 bpm: a rise such as a medication change.
    case rhrUp3

    public static func < (lhs: LevelShiftInjection, rhs: LevelShiftInjection) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }

    /// The series the step moves.
    public var series: LevelShiftShadow.Series {
        switch self {
        case .hrvDown20, .hrvDown10, .hrvUp20: .nightlyHRV
        case .rhrDown3, .rhrDown2, .rhrUp3: .sleepingRHR
        }
    }

    /// The step, in the series' unit (ln ms or bpm).
    public var size: Double {
        switch self {
        case .hrvDown20: -0.20
        case .hrvDown10: -0.10
        case .hrvUp20: 0.20
        case .rhrDown3: -3
        case .rhrDown2: -2
        case .rhrUp3: 3
        }
    }

    public var isRise: Bool { size > 0 }

    /// The long-term layer's key for the series.
    public var longTermKey: FeatureKey { series == .sleepingRHR ? .sleepRHR : .lnRMSSD }

    public var title: String {
        switch self {
        case .hrvDown20: "HRV −0.20 ln"
        case .hrvDown10: "HRV −0.10 ln"
        case .hrvUp20: "HRV +0.20 ln"
        case .rhrDown3: "Sleeping RHR −3 bpm"
        case .rhrDown2: "Sleeping RHR −2 bpm"
        case .rhrUp3: "Sleeping RHR +3 bpm"
        }
    }

    public func shift(startNight: Int) -> ReadingShift {
        series == .sleepingRHR
            ? ReadingShift(startNight: startNight, rhr: size, hrv: 0)
            : ReadingShift(startNight: startNight, rhr: 0, hrv: size)
    }

    /// The step's first life-plan night: 420 + (11 × user index mod 84), twelve weeks of weekdays after both layers are
    /// established (11 and 84 are coprime, so the first 84 users of a seed all start on different nights).
    public static func startNight(userIndex: Int) -> Int {
        nominalStartNight + (startStride * userIndex) % startSpread
    }

    public static let nominalStartNight = 420
    public static let startStride = 11
    public static let startSpread = 84
    /// Detection counts within this many nights after the start.
    public static let horizonNights = 120
    /// Production's transition (tier and acute layer) is read over this many nights after the start.
    public static let transitionNights = 56
}
