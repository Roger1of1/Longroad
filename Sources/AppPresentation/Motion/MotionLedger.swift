import Foundation

/// The notebook's memory of what has already been written or laid down, so that it happens once (docs/specs/notebook-motion.md,
/// "Ink writes": once written, ink never re-animates on scrolling back; it re-writes only when its data changes).
///
/// A place is a name for one spot of the notebook ("detail.slope.chart", "home.verdict"); a fingerprint stands for what that
/// spot shows (a hash of the chart's nights, a number's value, a sentence). Views are rebuilt often (Home's text starts afresh
/// whenever its schedule changes, a sheet is a new view each time it opens), so the memory is kept apart from them, for the life
/// of the process: a line drawn this morning is simply there when the page is opened again, and draws again tomorrow, when it
/// shows another night. Pure.
public struct MotionLedger: Sendable, Equatable {

    /// What recording a place's content found there.
    public enum Entry: Sendable, Equatable {
        /// Nothing had been recorded at the place.
        case first
        /// The place held something else (its fingerprint).
        case changed(from: Int)
        /// The place already held exactly this.
        case same
    }

    private var written: [String: Int] = [:]

    public init() {}

    /// Whether `place` already holds `fingerprint`.
    public func holds(_ place: String, _ fingerprint: Int) -> Bool {
        written[place] == fingerprint
    }

    /// What `place` holds; nil when nothing was recorded there.
    public func fingerprint(at place: String) -> Int? {
        written[place]
    }

    /// What recording `fingerprint` at `place` would find there, without recording it: a view looks before it draws, and
    /// records when its ink is actually written.
    public func entry(_ place: String, _ fingerprint: Int) -> Entry {
        guard let previous = written[place] else { return .first }
        return previous == fingerprint ? .same : .changed(from: previous)
    }

    /// Records that `place` now holds `fingerprint`, and says what it held before.
    @discardableResult
    public mutating func record(_ place: String, _ fingerprint: Int) -> Entry {
        let found: Entry = entry(place, fingerprint)
        written[place] = fingerprint
        return found
    }

    /// Forgets `place`, so that what it shows next counts as the first.
    public mutating func forget(_ place: String) {
        written[place] = nil
    }
}

extension MotionLedger.Entry {
    /// Ink writes here: the place is new, or shows other data than it did.
    public var writes: Bool {
        self != .same
    }

    /// Something else stood here before: a change, not a first appearance.
    public var replaces: Bool {
        if case .changed = self { return true }
        return false
    }
}

/// A fingerprint of what a place shows, for `MotionLedger`: the hash of its parts in order. It holds within one process, which
/// is as long as the ledger lives (Swift seeds its hashes anew at each launch).
public enum MotionFingerprint {
    public static func of<each Part: Hashable>(_ part: repeat each Part) -> Int {
        var hasher = Hasher()
        repeat hasher.combine(each part)
        return hasher.finalize()
    }
}
