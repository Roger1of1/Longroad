import SceneEngine

extension NotebookMark {
    /// 坡度四档的坡形记号（40 × 24 的模板记号）：首页坡度详情的四档表、价值说明第 1 页、走动节奏表的页边共用这一处。
    static func tier(_ slope: SlopeTier) -> NotebookMark {
        switch slope {
        case .flat: .tierFlat
        case .gentle: .tierGentle
        case .uphill: .tierUphill
        case .steep: .tierSteep
        }
    }
}
