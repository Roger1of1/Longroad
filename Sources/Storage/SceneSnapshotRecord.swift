import Foundation
import SwiftData

/// 第四层（阶段 3）：一次合成的场景快照。主 app 进程写、widget 进程只读最新一行
/// （规格 11.1、11.6）。只在 `VitalsSchema.V3` 出现，不涉及跨版本共享问题，是普通的
/// 顶层 `@Model` 类，不需要像 `EngineStateRecord`/`DailySettlement` 那样按版本嵌套。
@Model
public final class SceneSnapshotRecord {
    /// 生成这份快照时的当日周期号，便于人工排查对应哪一天。
    public var cycleID: String = ""
    /// 这份快照的生成时刻——`VitalsStore.latestSceneSnapshot()` 按它取最新一行，
    /// `saveSceneSnapshot` 按它裁剪只保留最近 `VitalsStore.keepSceneSnapshots` 行。
    public var generatedAt: Date = Date(timeIntervalSince1970: 0)
    /// 触发这次合成的原因（如 "settlement"、"postureOrPosition"、"sessionStart"，
    /// 与 `AppCoreConstants`/`ReloadBudget.Reason` 的 rawValue 对应；Storage 不校验取值）。
    public var reason: String = ""
    /// `SceneEngine.SceneSnapshot` 的 JSON。Storage 不 import SceneEngine，这里的 `payload`
    /// 是不透明字节，Storage 不自行解码。编解码**只经** `SceneEngine.SceneSnapshotCodec`
    /// （`.sortedKeys` + 日期 `.secondsSince1970`）：写入方 AppCore（Task 12 `SceneService`）与
    /// 读取方 widget 都用它——自己 `JSONDecoder()` 会按默认的 `.deferredToDate` 把「自 1970 起的秒数」
    /// 当成「自 2001 起的秒数」，日期静默偏 31 年、不抛错。格式版本随 `SceneParameters.sceneVersion`
    /// （即 `SceneEngine.version`）走，不另外在这一层加版本号。
    public var payload: Data = Data()

    public init(
        cycleID: String = "",
        generatedAt: Date = Date(timeIntervalSince1970: 0),
        reason: String = "",
        payload: Data = Data()
    ) {
        self.cycleID = cycleID
        self.generatedAt = generatedAt
        self.reason = reason
        self.payload = payload
    }
}
