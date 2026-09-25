import Foundation
import VitalsCore

extension AgeParameters {

    // MARK: - 阶段 7 Task 7：非步数活动的步当量（裁定 R-P7-33；核对日期 2026-09-25）

    /// 骑行、游泳、划船、椭圆机、滑雪、轮椅这类锻炼几乎不产生步数，只看步数的微生命与动作触发 2 会把它们当成「没动」
    ///（用户需求第八条：WHOOP Age 罚骑行者与轮椅使用者）。这里把它们的分钟按强度折成「步当量」，加进步数项的输入。
    /// **只进微生命步数项与动作触发 2**（同一口径），不进基准年龄（基准年龄本来就不含步数）。
    public enum Activity {

        /// 每分钟步当量：中等强度（3 ≤ MET < 6）100 步 / 分、剧烈（≥ 6 MET）130 步 / 分（Tudor-Locke C, et al. Br J Sports Med
        /// 2018;52:776–788，doi:10.1136/bjsports-2017-097628：成人步频 ≥ 100 步 / 分 ≈ 3 MET、≥ 130 步 / 分 ≈ 6 MET）。
        /// 把 MET 反推成步频是模型假设（证据弱），方法页写明；< 3 MET 不折（轻活动，与步数项的剂量表无关）。
        public static let moderateStepsPerMinute: Double = 100
        public static let vigorousStepsPerMinute: Double = 130
        public static let moderateMinimumMETs: Double = 3
        public static let vigorousMinimumMETs: Double = 6

        /// 手表没写 `HKMetadataKeyAverageMETs` 时按活动类别取的缺省 MET（Compendium of Physical Activities，Ainsworth 2011，
        /// doi:10.1249/MSS.0b013e31821ece12）。裁定值，规格未给（裁定 R-P7-A8，校准清单）：`WorkoutActivityKind` 分不出骑行与游泳，
        /// 非步数类取 5.0——这一类里一般强度条目最低的一档（椭圆机中等约 5，骑行一般约 7.5），不认识具体项目时宁可少折，落在中等档
        ///（100 步 / 分）；轮椅走 / 跑速锻炼取 4.0，同样落在中等档（证据弱）。其余类别不折，没有缺省值。
        public static func defaultMETs(for kind: WorkoutActivityKind) -> Double? {
            switch kind {
            case .nonAmbulatory: 5.0
            case .wheelchair: 4.0
            case .ambulatory, .lowIntensity, .other: nil
            }
        }

        /// 哪些类别折当量：非步数耐力类与轮椅。走跑类不折（步数已计）；低强度与其余不折。
        public static let creditedKinds: Set<WorkoutActivityKind> = [.nonAmbulatory, .wheelchair]

        /// 当量（扣去锻炼窗内已计的步 / 推动之后）占总量超过这个比例 → 低置信（R-P7-33：「或当量占比 > 50%」）。
        public static let lowConfidenceShare: Double = 0.5

        /// 轮椅使用者：1 次推动按 1 步（没有推动次数的剂量证据，方法页写明；全部标低置信）。
        public static let stepsPerPush: Double = 1
    }

    // MARK: - 阶段 7 Task 7：身体年龄的呈现类别（裁定 R-P7-33；规格 6.4）

    /// |显示 Δ| ≤ 4 → 与同龄人持平；≤ −5 → 更年轻；≥ +5 → 偏老（Oura ±5；Bonner 2022：年龄框架的负面情绪）。只是呈现口径，不进年龄换算。
    public enum Presentation {
        /// 持平带的半宽（含端点）。
        public static let onParMaximumYears: Int = 4
    }
}
