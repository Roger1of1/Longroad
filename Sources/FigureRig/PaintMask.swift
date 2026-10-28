/// Which cells of a part's image hold paint (`FigureRigArt.paint(_:)`): a grid of `FigureRigArt.paintCell`-pixel squares over
/// the image, row-major from its top-left. The strip layout reads it to slice a part where the paint is and to fit each strip
/// on the paint's extent.
struct PaintMask: Sendable, Equatable {
    let columns: Int
    let rows: Int
    private let bits: [Bool]

    /// `hex`: one bit per cell, row-major, most significant bit of each digit first (as `tools/figure-rig/gen_art.py` writes).
    init(columns: Int, rows: Int, hex: String) {
        self.columns = columns
        self.rows = rows
        var bits: [Bool] = []
        bits.reserveCapacity(columns * rows + 3)
        for character in hex.utf8 {
            let digit: UInt8
            switch character {
            case UInt8(ascii: "0")...UInt8(ascii: "9"): digit = character - UInt8(ascii: "0")
            case UInt8(ascii: "a")...UInt8(ascii: "f"): digit = character - UInt8(ascii: "a") + 10
            default: continue
            }
            for shift in [3, 2, 1, 0] { bits.append(digit >> UInt8(shift) & 1 == 1) }
        }
        precondition(bits.count >= columns * rows, "paint mask shorter than its grid")
        self.bits = Array(bits.prefix(columns * rows))
    }

    func isPainted(column: Int, row: Int) -> Bool {
        guard column >= 0, column < columns, row >= 0, row < rows else { return false }
        return bits[row * columns + column]
    }

    /// The painted extent, in cells, of the cells whose index along `axis` lies in `range` (clamped to the grid): the first and
    /// last painted index across the axis, or nil when none is painted.
    func extent(across axis: PaintAxis, alongCells range: ClosedRange<Int>) -> ClosedRange<Int>? {
        let alongCount = axis == .rows ? rows : columns
        let acrossCount = axis == .rows ? columns : rows
        let lo = max(0, range.lowerBound), hi = min(alongCount - 1, range.upperBound)
        guard lo <= hi else { return nil }
        var first = Int.max, last = Int.min
        for along in lo...hi {
            for across in 0..<acrossCount {
                let painted = axis == .rows ? isPainted(column: across, row: along) : isPainted(column: along, row: across)
                if painted {
                    first = min(first, across)
                    last = max(last, across)
                }
            }
        }
        return first <= last ? first...last : nil
    }

    /// The first and last painted cell index along `axis`, or nil for an empty mask.
    func extent(along axis: PaintAxis) -> ClosedRange<Int>? {
        let other: PaintAxis = axis == .rows ? .columns : .rows
        let count = axis == .rows ? columns : rows
        return extent(across: other, alongCells: 0...(count - 1))
    }
}

/// Which way a part's bone runs through its image: down the rows (a limb drawn more upright than level) or across the
/// columns.
enum PaintAxis: Sendable, Equatable {
    case rows
    case columns
}
