import SceneEngine

extension NotebookMark {
    /// 坡度四档的坡形记号（40 × 24 的模板记号）：首页坡度详情的四档表、价值说明第 1 页、走动节奏表的页边共用这一处。The four kinds of
    /// slope since 2 December 2026 (D-UI-24): Go's downhill, Steady's flat ground, Care's uphill, Recover's very steep slope.
    static func tier(_ slope: SlopeTier) -> NotebookMark {
        switch slope {
        case .go: .tierDownhill
        case .steady: .tierFlat
        case .care: .tierUphill
        case .recover: .tierSteep
        }
    }
}
