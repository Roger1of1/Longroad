import Foundation

/// Home's Notes section as paper (docs/specs/notebook-motion.md, "Paper settles"): open or closed, and whether the rows it
/// unfolded have been told to arrive. Opening takes two beats: the rows are put on the page where they start from (a little
/// low, not yet seen), then they arrive in order (`NotebookMotion.Paper.rowDelay`). A row that is rebuilt while the section
/// stays open is simply there. Folding has no order. Pure view state, held by the screen that owns the section.
public struct HomeNotesUnfold: Sendable, Equatable {
    /// The section is open.
    public private(set) var isOpen: Bool
    /// The rows of this opening have been told to arrive.
    public private(set) var rowsArrived: Bool

    /// A section that starts open was not unfolded by a tap: its rows are there.
    public init(isOpen: Bool = false) {
        self.isOpen = isOpen
        rowsArrived = isOpen
    }

    /// Opens the section: its rows are placed where they start from.
    public mutating func open() {
        guard !isOpen else { return }
        isOpen = true
        rowsArrived = false
    }

    /// Folds the section away. Its rows keep their place while it leaves.
    public mutating func close() {
        isOpen = false
    }

    public mutating func toggle() {
        if isOpen {
            close()
        } else {
            open()
        }
    }

    /// The rows are on the page: they may arrive. Nothing changes while the section is closed.
    public mutating func rowsAppeared() {
        guard isOpen else { return }
        rowsArrived = true
    }
}
