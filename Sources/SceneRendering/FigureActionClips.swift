import FigureRig
import Foundation

/// The action clips the app plays in Release over the walk (`FigureClip`, the parts lab's clip format, `clips/FORMAT.md`), as
/// `Resources/figure-clip-<name>.json`, read and checked once from the bundle. A clip that is missing or that the reader
/// refuses is nil, and the figure only walks.
///
/// Only the stretch is in the app (Roger, 30 October 2026: a stretch when a focus session ends, then the figure walks on;
/// `RigPoseSource`), and it is the stretch he approved then: the lab's stretch before rig v2, now frozen as
/// `examples/character-parts-lab/tools/fixtures/clips-v1/stretch.json` (the same file but its `$schema` path). The lab's
/// current clips, version 2 and 3 (the stretch among them, retuned), are FigureRig's bundle (`FigureClipLibrary.bundled`), which
/// the DEBUG previews and the trigger table play; the app's stretch moves to it when Roger chooses (`claude/animation-main`,
/// 31 October 2026). SceneRenderingTests and `tools/figure-rig/app-probe/run.sh check` compare this copy with the frozen one.
/// Sitting down to read waits for a seated drawing with a book from the illustrator, and the head scratch during long reading
/// for a reading pose on the skeleton.
enum FigureActionClips {
    /// The stretch at a focus session's end: 3 s, from the stand, on the body track.
    static let stretch: FigureClip? = clip(named: "stretch")

    /// The bundled clip `name`, read and checked, or nil.
    static func clip(named name: String) -> FigureClip? {
        guard let url = url(named: name), let data = try? Data(contentsOf: url) else { return nil }
        return try? FigureClip(json: data)
    }

    /// Where the bundle holds clip `name`'s file, if it does.
    static func url(named name: String) -> URL? {
        Bundle.module.url(forResource: "figure-clip-" + name, withExtension: "json")
    }
}
