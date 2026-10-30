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

    /// The clips bundled with FigureRig (the lab's `clips/`: sit down, sit idle, stand up, scratch head, stretch, …). A
    /// resource that does not read is left out; `loadBundled()` reports it.
    public static let bundled: FigureClipLibrary = (try? load(urls: resourceURLs(), skippingErrors: true)) ?? FigureClipLibrary()

    /// Reads every bundled clip: each JSON resource whose `format` is the clip format.
    public static func loadBundled() throws -> FigureClipLibrary {
        try load(urls: resourceURLs())
    }

    /// Reads the clip files at `urls`, keeping the order each lists its IK targets in; JSON that is not a clip (another
    /// `format`, such as the state table's `longroad-states` or the pose library's `longroad-poses`) is skipped.
    /// With `skippingErrors`, a file that does not read is left out instead of failing the whole library.
    public static func load(urls: [URL], skippingErrors: Bool = false) throws -> FigureClipLibrary {
        var library = FigureClipLibrary()
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            do {
                let parsed = try ClipJSON(Data(contentsOf: url))
                guard parsed.tree.object?["format"]?.string == FigureClip.format else { continue }
                library.add(try FigureClip(parsing: parsed.tree, ikListing: parsed.listing["ik"]))
            } catch where skippingErrors {
                continue
            }
        }
        return library
    }

    private static func resourceURLs() -> [URL] {
        // Paths, not URLs: the URL variant returns `[NSURL]` in swift-corelibs-foundation.
        Bundle.module.paths(forResourcesOfType: "json", inDirectory: nil).map { URL(fileURLWithPath: $0) }
    }
}
