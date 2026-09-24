import AgeEngine
import Foundation
import HealthKitSource
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 动作引擎的装配（阶段 4b Task 16），组合根（`App/AppEnvironment.swift`）经这里建：
/// - `lineReader`：字幕行的只读读取器，**随场景服务建一次**（不依赖档案），交给 `SceneService(actionLines:)`；
/// - `service`：结算后的决定、采纳、校准与周候选，**随档案重建**（持有档案与引擎服务），交给 `TriggerHub(actions:)` 与
///   `NotificationCoordinator(weeklyAction:)`。锻炼经 `MergedWorkoutReader`（WHOOP 读库 + Apple 现查，两边原始记录）。`lifeTable` 与
///   年龄结算同一张（校准重建回填日的微生命，裁定 R-A25）；寿命表加载失败时传 nil。
public enum ActionWiring {

    public static func lineReader(store: VitalsStore, calendar: Calendar, language: CopyLanguage) -> ActionLineReader {
        ActionLineReader(store: store, calendar: calendar, language: language)
    }

    public static func service(
        store: VitalsStore, engine: EngineService, health: HealthKitSource, defaults: SharedDefaults,
        profile: UserProfile, lifeTable: LifeTable?, now: @escaping @Sendable () -> Date, calendar: Calendar
    ) -> ActionService {
        ActionService(
            store: store, engine: engine, health: health, defaults: defaults, profile: profile, lifeTable: lifeTable, now: now,
            calendar: calendar
        )
    }
}
