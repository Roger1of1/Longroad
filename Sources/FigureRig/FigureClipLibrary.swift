import Foundation

/// Clips by name, for `FigureActionPlayer` (a clip's `next` names another clip in the same library).
///
/// `bundled` holds the parts lab's clips that ship with FigureRig: `Sources/FigureRig/Resources/*.json`, copied from
/// `examples/character-parts-lab/clips/` by `tools/figure-rig/sync_clips.py` (its `--check` runs in `tools/linux-check/run.sh`,
/// so the bundle cannot drift from the lab).
public struct FigureClipLibrary: Sendable, Equatable {
    public private(set) var clips: [String: FigureClip]

    public init(_ clips: [FigureClip] = []) {
        self.clips = [:]
        for clip in clips { add(clip) }
    }

    public subscript(name: String) -> FigureClip? { clips[name] }

    /// The clips' names, sorted.
    public var names: [String] { clips.keys.sorted() }

    /// Adds `clip`, replacing a clip of the same name.
    public mutating func add(_ clip: FigureClip) { clips[clip.name] = clip }

    /// The clips bundled with FigureRig (sit down, sit idle, stand up, scratch head, stretch). A resource that does not read
    /// is left out; `loadBundled()` reports it.
    public static let bundled: FigureClipLibrary = (try? loadBundled()) ?? FigureClipLibrary()

    /// Reads every bundled clip: each JSON resource whose `format` is the clip format.
    public static func loadBundled() throws -> FigureClipLibrary {
        try load(urls: resourceURLs())
    }

    /// Reads the clip files at `urls`; JSON that is not a clip (no clip `format`) is skipped.
    public static func load(urls: [URL]) throws -> FigureClipLibrary {
        var library = FigureClipLibrary()
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let tree = try JSONDecoder().decode(FigureClip.Value.self, from: Data(contentsOf: url))
            guard tree.object?["format"]?.string == FigureClip.format else { continue }
            library.add(try FigureClip(parsing: tree))
        }
        return library
    }

    private static func resourceURLs() -> [URL] {
        // Paths, not URLs: the URL variant returns `[NSURL]` in swift-corelibs-foundation.
        Bundle.module.paths(forResourcesOfType: "json", inDirectory: nil).map { URL(fileURLWithPath: $0) }
    }
}
