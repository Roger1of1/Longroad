import Foundation

/// 次要通道门变体 `AcuteTuning.GateVariant.skinNightsNeedRespiratory` 的逐通道记忆（阶段 7 Task 10）。现行门只要一个
/// 「最近一夜门证据」（`EngineSnapshot.lastSecondaryElevatedDay`）；变体要分得清证据来自呼吸率还是皮温，还要记呼吸率的中等升高。
/// 只在变体开启时写（`EngineSnapshot.gateMemory`）。与现行记忆一样是日历上的事实：两种重置都不清（门只回看 3 夜，自己会过期）。
public struct SecondaryGateMemory: Sendable, Equatable, Codable {
    /// 最近一夜呼吸率 z ≥ 门阈（2）的行下标。
    public var lastRespiratoryElevatedDay: Int?
    /// 最近一夜皮温 z ≥ 门阈、且不是 R4 热夜的行下标。
    public var lastSkinElevatedDay: Int?
    /// 最近一夜呼吸率 z ≥ 变体的支持阈（1）的行下标。
    public var lastRespiratorySupportDay: Int?
    /// 最近一行夜前白天零步心率辅助 z ≥ 门阈的行下标（门变体 `.withDaytimeHeartRate`，阶段 7 Task 13）。
    public var lastDaytimeHeartElevatedDay: Int?

    public init(
        lastRespiratoryElevatedDay: Int? = nil, lastSkinElevatedDay: Int? = nil, lastRespiratorySupportDay: Int? = nil,
        lastDaytimeHeartElevatedDay: Int? = nil
    ) {
        self.lastRespiratoryElevatedDay = lastRespiratoryElevatedDay
        self.lastSkinElevatedDay = lastSkinElevatedDay
        self.lastRespiratorySupportDay = lastRespiratorySupportDay
        self.lastDaytimeHeartElevatedDay = lastDaytimeHeartElevatedDay
    }

    /// 门在第 t 天开 ⇔ 窗（当夜与前 `nights − 1` 夜）里有呼吸率证据，或有皮温证据且窗里有一夜呼吸率 ≥ 支持阈。
    func isOpen(at t: Int, nights: Int) -> Bool {
        func within(_ day: Int?) -> Bool { day.map { t - $0 < nights } ?? false }
        return within(lastRespiratoryElevatedDay) || (within(lastSkinElevatedDay) && within(lastRespiratorySupportDay))
    }

    /// 白天零步心率这一路在第 t 天开 ⇔ 最近 `rows` 行（行 t、t − 1）里有一行白天 z ≥ 门阈。
    func daytimeHeartOpen(at t: Int, rows: Int) -> Bool {
        lastDaytimeHeartElevatedDay.map { t - $0 < rows } ?? false
    }
}
