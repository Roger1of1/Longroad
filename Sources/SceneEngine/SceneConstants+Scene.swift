import Foundation
import VitalsCore

extension SceneConstants {

    // MARK: - 规格 10.1 / 10.2 / 10.6 场景合成、15 参数总表（核对日期 2026-09-19）

    /// 坡度、位置与虚线投影、体型五档与平滑、精神头四档、不透明度、年龄行、晚间条目、字幕上限、时间线预算。
    /// 全部为初值、置信低（规格 10.1「初值，置信低」、10.2「产品判断，置信低」），设计稿定稿后固定。
    public enum Scene {

        // MARK: 坡度（规格 10.1 三要素表「坡度」行；屏幕视角角度，不是物理坡度）

        /// The four kinds of slope (Roger, 2 December 2026: "那个路的坡度要有下坡、平地、上坡和很陡坡"; D-UI-24, SceneEngine 3.14.0):
        /// downhill, flat, uphill and very steep, one per morning tier (`SlopeTier.degrees`). A negative angle descends to the
        /// right, the way the figure faces and walks. Until then Go was flat (0°) and Steady a gentle slope (5°).
        public enum Slope {
            /// Go: downhill, −6°.
            public static let downhillDegrees: Double = -6
            /// Steady: flat, 0°. A missing tier (PENDING / UNSCORABLE / provisional / TRAVEL / not assessed) draws it too, with
            /// `dashedGround` (spec 10.6, the line-art table).
            public static let flatDegrees: Double = 0
            /// Care: uphill, 11°.
            public static let uphillDegrees: Double = 11
            /// Recover: very steep, 18°.
            public static let steepDegrees: Double = 18
        }

        // MARK: 虚线投影（规格 10.1「虚线投影」）

        public enum Projection {
            /// 仅当 û − u > 0.05 时画出虚线。
            public static let minimumGap: Double = 0.05
            /// rate₁₂₀ = 最近 120 分钟的步数速率（初值，置信低）；速率本身由调用方（Task 12）按此窗口算好传入。
            public static let rateWindowMinutes: Double = 120
        }

        // MARK: 体型五档（规格 10.2 轴一；κ / σ / ρ 的数值是初值）

        public enum Body {
            /// 五档的 Δ 节点（档中心）：年轻二级 −5、年轻一级 −2.5、持平 0、偏老一级 +2.5、偏老二级 +5。
            /// 裁定值，规格只给档的整数区间（≤ −4 / −3…−2 / −1…+1 / +2…+3 / ≥ +4），节点取各档中心、两端外推 1。
            public static let tierCenters: [Double] = [-5, -2.5, 0, 2.5, 5]
            /// 脊柱弯曲 κ ∈ [0, 1]，与 `tierCenters` 逐档对应。
            public static let spineCurvature: [Double] = [0, 0.05, 0.15, 0.35, 0.50]
            /// 步幅系数 σ。
            public static let strideScale: [Double] = [1.15, 1.05, 1.00, 0.85, 0.70]
            /// 背包重量 ρ。
            public static let backpackWeight: [Double] = [0.3, 0.5, 0.7, 0.9, 1.0]
            /// 拄杖上线：平滑后 Δ ≥ +5 拄杖。阶段 7 Task 7（SceneEngine 3.4.0，裁定 R-P7-33）：与身体年龄的呈现类别对齐——|显示 Δ| ≤ 4 是
            /// 「与同龄人持平」，≥ 5 才说偏老（`AgeEngine.BodyAgePresentation`），画面不能在「持平」的人身上画拐杖（原为 +4）。
            public static let caneOnDelta: Double = 5
            /// 拄杖下线：平滑后 Δ < +4.5 收杖（滞回半档不变，避免 Δ 在 5 附近周更时拐杖闪烁；原为 +3.5）。
            public static let caneOffDelta: Double = 4.5
            /// κ 的量纲：脊柱三关节累计前倾角占 40° 的比例（渲染用，Task 13 分配到三关节）。
            public static let spineMaxDegrees: Double = 40
            /// 指数平滑半衰期 4 周（规格 10.2「半衰期 4 周的指数平滑」）。
            public static let halfLifeWeeks: Double = 4
            /// 每周更新的平滑系数 α = 1 − 2^(−1/4) = 0.15910；`smoothed = prev + α(Δ − prev)`。
            ///
            /// 与「约 3 个月平滑」（R-P7-33、用户需求 P2-10）数学等价、不改：指数平滑第 k 周前的权重 α(1 − α)^k，平均「年龄」
            /// Σ k·α(1 − α)^k = (1 − α)/α = 5.285 周；同样均龄的等权滑动窗长 N 满足 (N − 1)/2 = 5.285 → N ≈ 11.6 周 ≈ 3 个月
            ///（`BodyShapeTests` 钉住）。
            public static let weeklyAlpha: Double = 1 - pow(2, -1 / halfLifeWeeks)
            /// 上面那个均龄（周）：(1 − α) / α。只作文档与测试，不参与计算。
            public static var meanAgeWeeks: Double { (1 - weeklyAlpha) / weeklyAlpha }
        }

        // MARK: 精神头四档（规格 10.2 轴二；ε 眼睛高光不透明度、颈关节仰角、抬脚 × 骨架默认、步频 × 仅 app 内动画）

        public enum SpiritByTier {
            /// Go：1.0 / +8° / 1.0 / 1.10。
            public static let go = Spirit(eyeBrightness: 1.0, headPitchDegrees: 8, footLift: 1.0, cadenceScale: 1.10)
            /// Steady：0.8 / +3° / 0.85 / 1.00；状态档缺失也取 Steady（规格「状态档缺失：精神头取 Steady」）。
            public static let steady = Spirit(eyeBrightness: 0.8, headPitchDegrees: 3, footLift: 0.85, cadenceScale: 1.00)
            /// Care：0.6 / −3° / 0.6 / 0.90。
            public static let care = Spirit(eyeBrightness: 0.6, headPitchDegrees: -3, footLift: 0.6, cadenceScale: 0.90)
            /// Recover：0.4 / −8° / 0.4（拖着腿）/ 0.80。
            public static let recover = Spirit(eyeBrightness: 0.4, headPitchDegrees: -8, footLift: 0.4, cadenceScale: 0.80)
        }

        // MARK: 不透明度（规格 10.2「区间宽时小人略虚」；半宽来自 6.4 区间）

        public enum Opacity {
            /// 半宽 ≤ 1.5 岁全实。
            public static let fullHalfWidth: Double = 1.5
            /// 半宽 ≥ 3 岁到底。
            public static let minHalfWidth: Double = 3.0
            /// 到底的不透明度 0.7。
            public static let floor: Double = 0.7
            /// 线性段斜率系数：α = clamp(1 − slope × (hw − 1.5) / 1.5, 0.7, 1.0)。
            /// 裁定值（阶段 3 计划附录 B 第 4 条，2026-09-19，规格原值 0.2）：0.2 在 hw = 3 给 0.8，与同段文字「≥ 3 岁 0.7」矛盾，
            /// 取文字端点，系数改 0.3（= 1 − floor，使 hw = minHalfWidth 恰好到底）；规格 10.2 同步改。
            public static let slope: Double = 0.3
        }

        // MARK: 年龄行、晚间条目、字幕（规格 10.2 / 10.6）

        /// 点小人出年龄行，3 秒收回（规格 10.2「三秒收回」、10.6「年龄行的 3 秒收回条目」）。
        public static let ageLineDuration: TimeInterval = 3
        /// 20:00 晚间动作条目（规格 10.6「刷新」：结算时放入 20:00 晚间动作条目；条目起的字幕行取快照的 `eveningSubtitle`，3.3.0）。
        public static let eveningEntryHour: Int = 20

        public enum Subtitle {
            /// systemSmall 字幕的截断上限（规格 10.6「字幕行」≤ 12 字；渲染截断，参数本身不截）：中文 12、英文 22 字符
            ///（阶段 5 copy-en，裁定 R-P5-A1，`CopyBudget.subtitleSmall`）。
            public static func maxSmall(_ language: CopyLanguage) -> Int {
                CopyBudget.subtitleSmall.limit(language)
            }
            /// systemMedium：中文 ≤ 20 字、英文 ≤ 36 字符（`CopyBudget.subtitleMedium`）。
            public static func maxMedium(_ language: CopyLanguage) -> Int {
                CopyBudget.subtitleMedium.limit(language)
            }
        }

        // MARK: 时间线展开（规格 10.6「刷新」：条目预先算好，不消耗 reload 预算）

        public enum Timeline {
            /// 裁定值，规格未给：一次展开最多 48 条（按日 2 条/小时的量级；一天天气转换 ≤ 6、一场 4 小时会话的读/走端点 ≤ 20、
            /// 晚间与年龄行各 1，合计远在其下；超出按时间顺序截尾，靠下一次 reload 续上）。WidgetKit 没有硬上限，
            /// 但条目越多序列化与内存越重（规格 11.6 widget 内存 < 15 MB）。
            public static let maxEntries: Int = 48
        }
    }
}
