import Foundation

extension FigureStates {
    /// The director's table bundled with FigureRig (`Resources/states.json`, the parts lab's `clips/states.json`, copied by
    /// `tools/figure-rig/sync_clips.py` beside the clips), read against `FigureClipLibrary.bundled`; nil when it does not read.
    public static let bundled: FigureStates? = try? loadBundled()

    /// Reads the bundled table against `clips`.
    public static func loadBundled(clips: FigureClipLibrary = .bundled) throws -> FigureStates {
        guard let path = Bundle.module.path(forResource: "states", ofType: "json") else {
            throw FigureClip.FormatError(clip: "states", problems: ["no states.json in the bundle"])
        }
        return try FigureStates(json: Data(contentsOf: URL(fileURLWithPath: path)), clips: clips)
    }
}
