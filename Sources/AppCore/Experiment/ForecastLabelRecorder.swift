import FocusSession
import Foundation
import os
import SceneEngine
import Storage
import VitalsCore

/// 自评与打卡 → 精神预报标签事件（规格 10.3「校准」；阶段 4 计划 Task 11：会话自评 → `forecastLabel`；阶段 7 Task 22 / 26：
/// 感觉打卡 → `forecastCheckInLabel`，两者一起作校准与记分卡的标签）。
///
/// - 会话结束的自评：只收**本人结束的读书会话**（`referenceTime(forSession:)`），参考时刻 = 会话结束。运动会话的自评说的是那场运动
///   的感受，不是读书时的头脑清醒程度；3 小时兜底收尾多半是人已离开，事后的自评说明不了结束那一刻（与实验的自评归属同一理由，
///   `RatingAttribution`）。裁定：阶段 4 Task 11 简报没限定会话种类，这两类混进来会把别的构念当成天气的标签。
/// - 分段自评（`ExperimentUnitService.segmentRated`）：参考时刻 = 该读段结束。
/// - 预报输入取自评这一刻场景的（`SceneService.currentForecastInputs()`）；没有（无主睡眠且无心率）不落。
/// - Daytime sleep in those inputs is cut at the reference time (`ForecastInputs.daytimeSleepEnded(by:)`, SceneEngine 3.7.0, LP1
///   review): a nap that ended after the reference time, for example between a reading segment's end and a late rating, would
///   otherwise reach the weather class at the reference time through the clear window.
///
/// 事件挂在最新结算的周期上（库里没有为 ""），记录时刻 = 自评时刻。只在首击落定时调（调用方保证），写失败只记日志——标签不挡自评本身。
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

    /// 落一条标签。
    public func record(rating: SelfRating, referenceTime: Date, at: Date) async {
        await record(rating: rating.rawValue, kind: AppCoreConstants.ForecastCalibration.labelEventKind, referenceTime: referenceTime, at: at)
    }

    /// 感觉打卡的标签（阶段 7 Task 22）：`value` = 精力，没有精力用感觉（1–5）；落在 `checkInLabelEventKind`。阶段 7 Task 26 起校准与记分卡
    /// 把它与会话自评一起读（同时段只留最后一条，`ForecastCalibrationJob.checkInLabels`）。
    public func record(checkInValue value: Int, referenceTime: Date, at: Date) async {
        await record(rating: value, kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind, referenceTime: referenceTime, at: at)
    }

    private func record(rating: Int, kind: String, referenceTime: Date, at: Date) async {
        guard let current = await inputs() else {
            Self.logger.notice("没有预报输入（无主睡眠且无心率），这次自评不作精神预报标签")
            return
        }
        let label = ForecastLabel(referenceTime: referenceTime, rating: rating, inputs: current.daytimeSleepEnded(by: referenceTime))
        do {
            let cycleID = try await store.latestSettlement()?.cycleID ?? ""
            try await store.appendEvent(cycleID: cycleID, kind: kind, detail: try CanonicalJSON.encode(label), at: at)
        } catch {
            Self.logger.error("\(kind, privacy: .public) 事件写入失败：\(String(describing: error), privacy: .public)")
        }
    }
}
