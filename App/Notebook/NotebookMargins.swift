import SwiftUI

/// How what is written on a sheet stands on its paper (D-UI-30, 26 December 2026): one value in the environment (`notebookMargins`), read by the
/// pieces the sheets share (`DetailSheetFrame`, `PageFrame`, `DetailPiece`, `NotebookCard`, Details) and set at the root of the sheets the scene
/// Home opens. Whoever says nothing keeps the notebook's margin.
enum NotebookMargins: Sendable {
    /// The notebook's own: the red double rule with the icons' column at its left, the words from 72 pt on. Settings, the methods, the first
    /// run, the paywall, and every sheet of the classic Home, and so of the public build.
    case column
    /// One margin on both sides, 20 pt for the cards and boxes and 22 for the words, on paper without the rule and with half its grid:
    /// Details and the pages behind the scene Home's picture.
    case even

    /// Where the words on the sheet itself begin and how far from its other edge they end (72 to 380 pt on a 402-pt screen in the column,
    /// 22 to 380 with even margins).
    var textLeading: CGFloat { self == .even ? Self.evenText : NotebookMetrics.textLeading }
    var textTrailing: CGFloat { Self.evenText }
    /// Where the cards begin, in the column just covering the margin rule (56-386 pt on a 402-pt screen), and where they end.
    var pieceLeading: CGFloat { self == .even ? Self.evenPiece : 56 }
    var pieceTrailing: CGFloat { self == .even ? Self.evenPiece : NotebookMetrics.pieceInset }

    /// How much further in than a page's a card stands that spans the whole sheet, with marks in its left column.
    var spanInset: CGFloat { pieceTrailing - NotebookMetrics.pieceInset }

    /// How far a card reaches past the words' column it is laid in.
    var pieceOutset: EdgeInsets {
        EdgeInsets(top: 0, leading: textLeading - pieceLeading, bottom: 0, trailing: textTrailing - pieceTrailing)
    }

    /// What the words on a card keep from that column, so that there are `NotebookMetrics.pieceTextInset` points of card on either side of
    /// them; on the notebook's margin the column is theirs at the left.
    var pieceTextInsets: EdgeInsets {
        EdgeInsets(
            top: 0, leading: NotebookMetrics.pieceTextInset - pieceOutset.leading, bottom: 0,
            trailing: NotebookMetrics.pieceTextInset - pieceOutset.trailing
        )
    }

    /// The close mark, in its 44 pt.
    var closeMark: CGFloat { self == .even ? 20 : NotebookMetrics.smallIcon }

    /// The printed grid's strength beside the notebook's own.
    var gridStrength: Double { self == .even ? 0.5 : 1 }

    private static let evenText: CGFloat = 22
    private static let evenPiece: CGFloat = 20
}

private struct NotebookMarginsKey: EnvironmentKey {
    static let defaultValue = NotebookMargins.column
}

extension EnvironmentValues {
    /// How the sheet these views are written on keeps its margins.
    var notebookMargins: NotebookMargins {
        get { self[NotebookMarginsKey.self] }
        set { self[NotebookMarginsKey.self] = newValue }
    }
}
