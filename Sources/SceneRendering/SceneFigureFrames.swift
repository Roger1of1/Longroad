import CoreGraphics
import Foundation
import ImageIO
import SceneEngine
import Synchronization
import SwiftUI

/// The drawn figure's frames for the scene Home (D-UI-23, 1 December 2026): the packer's table and files (`SceneFrameTable`,
/// tools/drawn-home/pack.py), read from one folder, and what Home's picture draws from them: for a state and an age, the clip
/// that plays (`SceneFrameReels`) at the clock's time, dissolving from the one before (`SceneFramePlayhead`).
///
/// Set as the environment's `sceneFigureFrames` (only the scene Home sets it: `SceneHomePicture`), it replaces the rig's figure
/// in `WatercolorFigureLayer`, moving and still: no bone of the rig is drawn there any more. Nil, the default, draws the rig's
/// figure exactly as before (the classic Home of the App Store build, the onboarding example, the widgets).
///
/// Frames are decoded with ImageIO when first asked for (lossy WebP, alpha lossless) and kept, the oldest dropped once the kept
/// ones pass `budget` bytes (a frame is 0.3 to 1.5 MB decoded): a short loop (the grown-up's walk, 15 frames, 16 MB) stays
/// decoded whole after its first pass, so it costs no decoding while it plays; a long one (a run, the child's sequences) is
/// decoded as it plays, the next frames ahead of the playhead off the main thread. The files are read mapped, so a clip costs
/// nothing until it plays.
public final class SceneFigureFrames: @unchecked Sendable {
    /// What one shot draws: `current` at `mix` over `previous` (the clip it dissolves from) at 1 − `mix`.
    public struct Shot {
        public let current: SceneDrawnFigure
        public let previous: SceneDrawnFigure?
        public let mix: Double
    }

    /// The most bytes of decoded frames kept (4 bytes a pixel).
    static let budget: Int = 24 << 20
    /// How many frames after the one drawn are decoded ahead.
    static let ahead: Int = 2

    public let table: SceneFrameTable
    /// The shader library that holds the Metal function `standOnSlope` (3 December 2026: the app's own,
    /// App/Home/Scene/StandOnSlope.metal), with which each frame's low body is bent to the slope (`SceneStandOnSlope`); nil: every
    /// frame stands as drawn.
    public let slopeShaders: ShaderLibrary?
    private let folder: URL

    private struct Key: Hashable, Sendable {
        let clip: String
        let index: Int
    }

    /// A decoded frame. ImageIO's images are immutable once made, so one may be read from any thread.
    private struct Decoded: @unchecked Sendable {
        let image: CGImage

        var bytes: Int { image.width * image.height * 4 }
    }

    private struct State {
        var playhead = SceneFramePlayhead()
        var files: [String: Data] = [:]
        var images: [Key: Decoded] = [:]
        var recency: [Key] = []
        var keptBytes: Int = 0
        var pending: Set<Key> = []
    }

    private let state = Mutex(State())
    private let decoding = DispatchQueue(label: "scene-figure-frames.decode", qos: .userInitiated)

    /// The frames whose table is `url` (the files beside it), bent to a slope with `slopeShaders` where it is given; nil, with
    /// one console line saying why, when the table cannot be read or names a file that is not there. A clip whose ground cannot
    /// be read stands as drawn, and the console says so.
    public static func load(table url: URL, slopeShaders: ShaderLibrary? = nil) -> SceneFigureFrames? {
        do {
            let table: SceneFrameTable = try SceneFrameTable.read(Data(contentsOf: url))
            let folder: URL = url.deletingLastPathComponent()
            for (name, clip) in table.clips where !FileManager.default.fileExists(atPath: folder.appendingPathComponent(clip.file).path) {
                print("[drawn-home] \(name): \(clip.file) is missing; the rig draws the figure")
                return nil
            }
            for name in table.unreadableGrounds {
                print("[drawn-home] \(name): its ground cannot be read; it stands as drawn on a slope")
            }
            return SceneFigureFrames(table: table, folder: folder, slopeShaders: slopeShaders)
        } catch {
            print("[drawn-home] \(url.lastPathComponent) cannot be read (\(error)); the rig draws the figure")
            return nil
        }
    }

    init(table: SceneFrameTable, folder: URL, slopeShaders: ShaderLibrary? = nil) {
        self.table = table
        self.folder = folder
        self.slopeShaders = slopeShaders
    }

    /// The figure's pictures for `state` at `age`: at `time` (seconds since the reference date) the clip's frame at that moment,
    /// dissolving from the clip before; with no time (a still: Reduce Motion, critical heat) or a `freezeAt` (the UI tests'
    /// `-DVFigureAt`), the clip's frame at that time alone (0: its first). An idle state with a minute (`SceneIdleSchedule`, 2
    /// December 2026) rests on its rest clip and plays its actions from second 50 of every minute, each from its first frame; its
    /// still is the rest clip's first frame. Nil when no clip of the table plays the state or a frame cannot be decoded.
    public func shot(_ frameState: SceneFrameState, age: SceneFrameAge, time: TimeInterval?, freezeAt: Double? = nil) -> Shot? {
        let clips: [String: SceneFrameTable.Clip] = table.clips
        let has: (String) -> Bool = { clips[$0] != nil }
        let length: (String) -> TimeInterval = { name in
            guard let found = clips[name], found.fps > 0 else { return 0 }
            return Double(found.frames.count) / Double(found.fps)
        }
        let moment: TimeInterval = freezeAt ?? time ?? 0
        let idle: (clip: String, time: TimeInterval)? = SceneIdleSchedule.playing(
            frameState, age: age, at: moment, has: has, length: length
        )
        guard let name = idle?.clip ?? SceneFrameReels.clip(frameState, age: age, has: has), let clip = clips[name] else {
            return nil
        }
        let shape: (String) -> (fps: Int, count: Int) = { other in
            guard let found = clips[other] else { return (fps: 1, count: 1) }
            return (fps: found.fps, count: found.frames.count)
        }
        let played: SceneFramePlayhead.Shot
        if let time, freezeAt == nil {
            let reading: TimeInterval? = idle?.time
            played = state.withLock { $0.playhead.advance(to: name, at: time, reading: reading, frames: shape) }
        } else {
            let at: TimeInterval = time == nil && freezeAt == nil ? 0 : (idle?.time ?? moment)
            let index: Int = SceneFramePlayhead.index(at: at, fps: clip.fps, count: clip.frames.count)
            played = SceneFramePlayhead.Shot(current: .init(clip: name, index: index), previous: nil, mix: 1)
        }
        guard let current = figure(played.current) else { return nil }
        let previous: SceneDrawnFigure? = played.previous.flatMap { figure($0) }
        decodeAhead(after: played.current, in: clip)
        return Shot(current: current, previous: previous, mix: previous == nil ? 1 : played.mix)
    }

    /// One frame as a drawn figure, decoded now if it is not kept, with its clip's contact with the ground.
    private func figure(_ frame: SceneFramePlayhead.Frame) -> SceneDrawnFigure? {
        guard let clip = table.clips[frame.clip], let image = image(Key(clip: frame.clip, index: frame.index)) else { return nil }
        var drawn: SceneDrawnFigure? = SceneDrawnFigure(image: image, pixelsPerUnit: table.pixelsPerUnit,
                                                         originPixel: CGPoint(x: clip.originX, y: clip.originY))
        drawn?.slopeContact = clip.ground
        return drawn
    }

    private func image(_ key: Key) -> CGImage? {
        if let kept = state.withLock({ $0.images[key] }) { return kept.image }
        guard let decoded = decode(key) else { return nil }
        keep(decoded, for: key)
        return decoded.image
    }

    private func decodeAhead(after frame: SceneFramePlayhead.Frame, in clip: SceneFrameTable.Clip) {
        let count: Int = clip.frames.count
        for step in 1...Self.ahead {
            let key = Key(clip: frame.clip, index: (frame.index + step) % count)
            let claimed: Bool = state.withLock { state in
                guard state.images[key] == nil, !state.pending.contains(key) else { return false }
                state.pending.insert(key)
                return true
            }
            guard claimed else { continue }
            decoding.async { [self] in
                let decoded: Decoded? = decode(key)
                state.withLock { _ = $0.pending.remove(key) }
                if let decoded { keep(decoded, for: key) }
            }
        }
    }

    private func keep(_ decoded: Decoded, for key: Key) {
        state.withLock { state in
            if let old = state.images[key] {
                state.keptBytes -= old.bytes
            } else {
                state.recency.append(key)
            }
            state.images[key] = decoded
            state.keptBytes += decoded.bytes
            // The oldest go first; the frame just kept and the few before it stay whatever their size.
            while state.keptBytes > Self.budget, state.recency.count > Self.ahead + 1 {
                let oldest: Key = state.recency.removeFirst()
                if let dropped = state.images.removeValue(forKey: oldest) {
                    state.keptBytes -= dropped.bytes
                }
            }
        }
    }

    /// The frame's bytes from its clip's file (read mapped, once), decoded by ImageIO into a bitmap now.
    private func decode(_ key: Key) -> Decoded? {
        guard let clip = table.clips[key.clip], clip.frames.indices.contains(key.index) else { return nil }
        let file: Data? = state.withLock { state -> Data? in
            if let read = state.files[clip.file] { return read }
            guard let read = try? Data(contentsOf: folder.appendingPathComponent(clip.file), options: .alwaysMapped) else {
                return nil
            }
            state.files[clip.file] = read
            return read
        }
        let range: Range<Int> = clip.frames[key.index]
        guard let file, range.upperBound <= file.count else { return nil }
        let bytes: Data = file.subdata(in: range)
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return nil }
        let options: CFDictionary = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, options), image.width == clip.width,
              image.height == clip.height
        else { return nil }
        return Decoded(image: image)
    }
}

/// The environment's drawn frames, nil by default: the rig's figure.
struct SceneFigureFramesKey: EnvironmentKey {
    static let defaultValue: SceneFigureFrames? = nil
}

extension EnvironmentValues {
    /// The drawn figure's frames to draw the figure from instead of the rig (`SceneFigureFrames`; the scene Home sets them); nil,
    /// the rig's figure.
    public var sceneFigureFrames: SceneFigureFrames? {
        get { self[SceneFigureFramesKey.self] }
        set { self[SceneFigureFramesKey.self] = newValue }
    }
}
