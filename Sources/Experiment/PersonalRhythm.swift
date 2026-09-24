import Foundation
import FocusSession
import VitalsCore

/// 每档节奏的解析：实验结论回写成个人节奏默认值（规格 9.2、10.5；阶段 4 计划 Task 10）。开始会话与没有实验时都走它。
///
/// 顺序：
/// 1. **用户覆盖**（设置页 `RhythmOverrides[tier]`）优先，整格照用——用户亲手定的是一对节奏，不与赢家拼接；
/// 2. 否则从规格 10.5 的表节奏（`Rhythm.standard(for:)`）出发：走动因子已定案 → 走动分钟换成赢家（高 10 / 低 5），
///    间隔因子已定案 → 读段分钟换成赢家（高 25 / 低 50）；随机中与回表的因子保留表值。
///
/// 回写**不写进**用户的 `RhythmOverrides`：「用户亲手改的」与「实验得出的」始终分得开，清掉覆盖就回到实验得出的默认。
/// 赢家对四档一视同仁（实验本身就在所有档上随机化同样的两组分钟数）。
public enum PersonalRhythm {
    public static func resolve(tier: StatusTier?, userOverrides: RhythmOverrides, modes: [ExperimentFactor: FactorMode]) -> Rhythm {
        if let override = userOverrides[tier] {
            return override
        }
        return personalDefault(tier: tier, modes: modes)
    }

    /// 不看用户覆盖的个人默认（上面第 2 步）。实验计划的 `ExperimentContext.tableRhythm` 用它：跳过随机化的会话
    ///（急性候选日、实验关闭）整场用个人默认，回表的因子取它的表值。
    public static func personalDefault(tier: StatusTier?, modes: [ExperimentFactor: FactorMode]) -> Rhythm {
        let table = Rhythm.standard(for: tier)
        return Rhythm(
            readingMinutes: minutes(.readingInterval, mode: modes[.readingInterval], table: table.readingMinutes),
            walkingMinutes: minutes(.walkLength, mode: modes[.walkLength], table: table.walkingMinutes)
        )
    }

    private static func minutes(_ factor: ExperimentFactor, mode: FactorMode?, table: Int) -> Int {
        switch mode ?? .randomized {
        case .fixedHigh: factor.minutes(high: true)
        case .fixedLow: factor.minutes(high: false)
        case .randomized, .tableDefault: table
        }
    }
}
