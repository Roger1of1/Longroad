import FocusSession
import Foundation
import os
import SceneEngine
import Storage
import VitalsCore

/// 自评与打卡 → 精神预报标签事件（规格 10.3「校准」；阶段 4 计划 Task 11：会话自评 → `forecastLabel`；阶段 7 Task 22 / 26：
/// 感觉打卡 → `forecastCheckInLabel`). Since SceneEngine 3.7.0 only the check-in energy labels calibrate and score the forecast
/// (see Outcomes below).
///
/// - 会话结束的自评：只收**本人结束的读书会话**（`referenceTime(forSession:)`），参考时刻 = 会话结束。运动会话的自评说的是那场运动
///   的感受，不是读书时的头脑清醒程度；3 小时兜底收尾多半是人已离开，事后的自评说明不了结束那一刻（与实验的自评归属同一理由，
///   `RatingAttribution`）。裁定：阶段 4 Task 11 简报没限定会话种类，这两类混进来会把别的构念当成天气的标签。
/// - 分段自评（`ExperimentUnitService.segmentRated`）：参考时刻 = 该读段结束。
/// - 预报输入取自评这一刻场景的（`SceneService.currentForecastInputs()`）；没有（无主睡眠且无心率）不落。
/// - Daytime sleep in those inputs is cut at the reference time (`ForecastInputs.daytimeSleepEnded(by:)`, SceneEngine 3.8.0, LP1
///   review): a nap that ended after the reference time, for example between a reading segment's end and a late rating, would
///   otherwise reach the weather class at the reference time through the clear window.
///
/// 事件挂在最新结算的周期上（库里没有为 ""），记录时刻 = 自评时刻。只在首击落定时调（调用方保证），写失败只记日志——标签不挡自评本身。
///
/// Outcomes (SceneEngine 3.7.0, research handoff LP2): session and reading-stretch self-ratings are written as `.sessionRating`
/// labels (session satisfaction, the personal-experiment outcome — kept, but not used as future energy); a check-in writes one
/// `.energy` label when the energy question was answered and one `.feeling` label for the feel answer
/// (`ForecastLabel.checkInLabels`). There is no `energy ?? feel` fallback: only declared energy answers calibrate the forecast.
public struct ForecastLabelRecorder: Sendable {
    private let store: VitalsStore
    private let inputs: @Sendable () async -> ForecastInputs?
    private static let logger = Logger(subsystem: "com.longroad.app", category: "forecast")

    /// - `inputs`：此刻的预报输入（生产传 `SceneService.currentForecastInputs()`）；nil = 没有预报输入，不落。
    public init(store: VitalsStore, inputs: @escaping @Sendable () async -> ForecastInputs?) {
        self.store = store
        self.inputs = inputs
    }

    /// 会话结束自评的参考时刻：本人结束（`.user`）的读书会话 → 结束时刻；运动会话、兜底收尾、未结束 → nil（不落）。
    public static func referenceTime(forSession state: FocusSessionState) -> Date? {
        guard state.kind == .reading, state.endReason == .user else { return nil }
        return state.end
    }

    /// A session or reading-stretch self-rating: one `.sessionRating` label in `labelEventKind`.
    public func record(rating: SelfRating, referenceTime: Date, at: Date) async {
        await record(kind: AppCoreConstants.ForecastCalibration.labelEventKind, referenceTime: referenceTime, at: at) { inputs in
            [ForecastLabel.sessionRating(rating.rawValue, referenceTime: referenceTime, inputs: inputs)]
        }
    }

    /// A feel check-in (phase 7 Task 22; LP2): one `.energy` label when `energy` was answered and one `.feeling` label for `feel`,
    /// both in `checkInLabelEventKind` with the same reference time and record time. The weekly job keeps only the latest check-in
    /// of each local day and part of the day, with all of its labels (`ForecastCalibrationJob.checkInLabels`, R-P7-F5), so a later
    /// check-in without energy leaves that slot without an energy label. `checkInID` links both labels to their `feelCheckIn` event
    /// (`ForecastLabel.checkInID`, 31 October 2026); nil leaves the link out.
    public func record(checkInFeel feel: Int, energy: Int?, referenceTime: Date, at: Date, checkInID: String? = nil) async {
        await record(kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind, referenceTime: referenceTime, at: at) { inputs in
            ForecastLabel.checkInLabels(feel: feel, energy: energy, referenceTime: referenceTime, inputs: inputs, checkInID: checkInID)
        }
    }

    /// Reads the current inputs once, cuts their daytime sleep at `referenceTime` (LP1), and appends every label built from them
    /// in one write.
    private func record(kind: String, referenceTime: Date, at: Date, labels: (ForecastInputs) -> [ForecastLabel]) async {
        guard let current = await inputs() else {
            Self.logger.notice("没有预报输入（无主睡眠且无心率），这次自评不作精神预报标签")
            return
        }
        let cut = current.daytimeSleepEnded(by: referenceTime)
        do {
            let cycleID = try await store.latestSettlement()?.cycleID ?? ""
            var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
            for label in labels(cut) {
                entries.append((cycleID: cycleID, kind: kind, detail: try CanonicalJSON.encode(label), at: at))
            }
            try await store.appendEvents(entries)
        } catch {
            Self.logger.error("\(kind, privacy: .public) 事件写入失败：\(String(describing: error), privacy: .public)")
        }
    }
}
