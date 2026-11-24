import Foundation

/// The scene Home's words in its sketch states (`SceneHomeSketch`; UI plan lane 3, part 2).
extension SceneHomeWords {

    /// The words with only the notes that hold a reading (a morning without a sleep record: "Day so far · 34%", not "Energy · …").
    public var withReadingsOnly: SceneHomeWords {
        let kept: [Annotation] = annotations.filter { annotation in
            if case .pending = annotation.value { return false }
            return true
        }
        return SceneHomeWords(why: why, annotations: kept)
    }

    /// The words without notes (the first run).
    public var withoutNotes: SceneHomeWords {
        SceneHomeWords(why: why, annotations: [])
    }
}
