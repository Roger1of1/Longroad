import SceneEngine

extension NotebookMark {
    /// The four slopes' marks (templates of 40 × 24), one set for the week in Details, the tour's first page and the activity page. The four
    /// kinds of slope since 2 December 2026 (D-UI-24): Go's downhill, Steady's flat ground, Care's uphill, Recover's very steep slope.
    static func tier(_ slope: SlopeTier) -> NotebookMark {
        switch slope {
        case .go: .tierDownhill
        case .steady: .tierFlat
        case .care: .tierUphill
        case .recover: .tierSteep
        }
    }
}
