import FigureRig
import Foundation

/// The action clips the app plays over the walk (`FigureClip`, the parts lab's clip format, `clips/FORMAT.md`): byte-for-byte
/// copies of the lab's `examples/character-parts-lab/clips/<name>.json` as `Resources/figure-clip-<name>.json`, read and checked
/// once from the bundle. A clip that is missing or that the reader refuses is nil, and the figure only walks.
///
/// Only the stretch is in the app (Roger, 30 October 2026: a stretch when a focus session ends, then the figure walks on;
/// `RigPoseSource`). Sitting down to read waits for a seated drawing with a book from the illustrator, and the head scratch during
/// long reading for a reading pose on the skeleton. After changing a lab clip, copy it again:
/// `cp examples/character-parts-lab/clips/stretch.json Sources/SceneRendering/Resources/figure-clip-stretch.json`
/// (SceneRenderingTests and `tools/figure-rig/app-probe/run.sh check` compare the two).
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
