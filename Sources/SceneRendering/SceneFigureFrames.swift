import CoreGraphics
import Foundation
import ImageIO
import SceneEngine
import Synchronization
import SwiftUI

/// The drawn figure's frames for the scene Home (D-UI-23, 1 December 2026): the packer's table and files (`SceneFrameTable`,
/// tools/drawn-home/pack.py), read from one folder, and what Home's picture draws from them: for a state and an age, the clip
/// that plays (`SceneFrameReels`) at the clock's time, dissolving from the one before (`SceneFramePlayhead`); an idle state
/// whose composition has a drawn move (`SceneFrameTable.idleCell(_:age:)`, 2 December 2026) rests on its rest clip and plays its
/// moves from each glance on (`SceneIdleTimeline`). What plays is the picture's own (`SceneFigurePlayer`); the frames are shared.
///
/// Set as the environment's `sceneFigureFrames` (only the scene Home sets it: `SceneHomePicture`), it replaces the rig's figure
/// in `WatercolorFigureLayer`, moving and still: no bone of the rig is drawn there any more. Nil, the default, draws the rig's
/// figure exactly as before (the classic Home of the App Store build, the onboarding example, the widgets).
///
/// Frames are decoded with ImageIO when first asked for (lossy WebP, alpha lossless) and kept, the oldest dropped once the kept
/// ones pass `budget` bytes (a frame is 0.3 to 1.5 MB decoded): a walk or a run stays decoded whole after its first pass, so it
/// costs no decoding while it plays; a longer clip (the child's sequences) is decoded as it plays, the next frames ahead of the
/// playhead off the main thread. The files are read mapped, so a clip costs nothing until it plays.
///
/// Each frame is stood on the ground as it is decoded (2 December 2026, `SceneFrameGround`): bent for the slope the figure stands
/// on, dropped onto the line and its near-ground parts snapped onto it, as its clip's ground says; the kept frame is the stood one,
/// with its own ground point, so a slope costs its bend once per frame. A clip without a ground is drawn as packed.
public final class SceneFigureFrames: @unchecked Sendable {
    /// What one shot draws: `current` at `mix` over `previous` (the clip it dissolves from) at 1 − `mix`.
    public struct Shot {
        public let current: SceneDrawnFigure
        public let previous: SceneDrawnFigure?
        public let mix: Double
    }

    /// The most bytes of decoded frames kept (4 bytes a pixel): room for the longest loop he walks or runs, stood on the steepest
    /// slope, beside the frames of a change. At 30 drawings a second (25 December 2026) the older man's walk is 45 frames, 43 MB
    /// there, the child's run 60 frames, 52 MB; the grown-up's walk is 29 MB (24 MB were enough at 15 a second).
    static let budget: Int = 64 << 20
    /// How many frames after the one drawn are decoded ahead.
    static let ahead: Int = 2

    public let table: SceneFrameTable
    private let folder: URL
    /// Each idle state's composition at each age with a drawn move, by its key (`SceneFrameTable.idleCell(_:age:)`).
    private let cells: [String: SceneIdleCell]

    private struct Key: Hashable, Sendable {
        let clip: String
        let index: Int
        /// The slope the frame stands on, in hundredths of a degree.
        let slope: Int
    }

    /// A decoded frame, stood on its slope, and its ground point. Images are immutable once made, so one may be read from any
    /// thread.
    private struct Decoded: @unchecked Sendable {
        let image: CGImage
        let originX: Double
        let originY: Double

        var bytes: Int { image.width * image.height * 4 }
    }

    private struct State {
        var files: [String: Data] = [:]
        var images: [Key: Decoded] = [:]
        var recency: [Key] = []
        var keptBytes: Int = 0
        var pending: Set<Key> = []
        /// The frames of the shot asked for last.
        var last: Set<Key> = []
    }

    private let state = Mutex(State())
    private let decoding = DispatchQueue(label: "scene-figure-frames.decode", qos: .userInitiated)

    /// The frames whose table is `url` (the files beside it); nil, with one console line saying why, when the table cannot be
    /// read or names a file that is not there.
    public static func load(table url: URL) -> SceneFigureFrames? {
        do {
            let table: SceneFrameTable = try SceneFrameTable.read(Data(contentsOf: url))
            let folder: URL = url.deletingLastPathComponent()
            for (name, clip) in table.clips where !FileManager.default.fileExists(atPath: folder.appendingPathComponent(clip.file).path) {
                print("[drawn-home] \(name): \(clip.file) is missing; the rig draws the figure")
                return nil
            }
            return SceneFigureFrames(table: table, folder: folder)
        } catch {
            print("[drawn-home] \(url.lastPathComponent) cannot be read (\(error)); the rig draws the figure")
            return nil
        }
    }

    init(table: SceneFrameTable, folder: URL) {
        self.table = table
        self.folder = folder
        var cells: [String: SceneIdleCell] = [:]
        for age in SceneFrameAge.allCases {
            for state in SceneFrameState.allCases {
                if let cell = table.idleCell(state, age: age) { cells[cell.key] = cell }
            }
        }
        self.cells = cells
    }

    /// The figure's pictures for `state` at `age`: at `time` (seconds since the reference date) the clip's frame at that moment,
    /// dissolving from the clip before, as `player` has it (`SceneFigurePlay`: an idle state's moves, a change of posture's
    /// transitions, none while he `travels`); with no time (a still: Reduce Motion, critical heat) or a `freezeAt` (the UI tests'
    /// `-DVFigureAt`), the clip's frame at that time alone (0: its first), of an idle state its rest clip's, and the road stands
    /// where it is. Each frame stands on ground rising to the right at `slopeDegrees` (the figure's slope,
    /// `PlaceholderLayout.figureSlopeDegrees`; a downhill below 0). Nil when no clip of the table plays the state or a frame cannot
    /// be decoded.
    public func shot(
        _ frameState: SceneFrameState, age: SceneFrameAge, player: SceneFigurePlayer, time: TimeInterval?, freezeAt: Double? = nil,
        slopeDegrees: Double = 0, travels: Bool = false
    ) -> Shot? {
        let clips: [String: SceneFrameTable.Clip] = table.clips
        let has: (String) -> Bool = { clips[$0] != nil }
        let cell: SceneIdleCell? = cells[SceneMoves.key(frameState, age: age)]
        guard let name = cell?.rest ?? SceneFrameReels.clip(frameState, age: age, has: has), let clip = clips[name] else {
            return nil
        }
        let slope: Int = Self.slopeKey(slopeDegrees)
        let played: SceneFramePlayhead.Shot
        var coming: [SceneFramePlayhead.Frame] = []
        if let time, freezeAt == nil {
            let moment: SceneFigurePlay.Moment? = player.play.withLock { play in
                play.show(name, moves: cell, of: clips, at: time, level: slope == 0, travels: travels)
            }
            guard let moment else { return nil }
            played = moment.shot
            coming = moment.coming
        } else {
            let rest: SceneFramePlayhead.Reel = .loop(name, fps: clip.fps, count: clip.frames.count)
            played = SceneFramePlayhead.Shot(current: rest.frame(at: freezeAt ?? 0), previous: nil, mix: 1)
        }
        let asked: [Key] = [played.current, played.previous].compactMap { $0 }.map { Key(clip: $0.clip, index: $0.index, slope: slope) }
        state.withLock { $0.last = Set(asked) }
        guard let current = figure(played.current, slope: slope) else { return nil }
        let previous: SceneDrawnFigure? = played.previous.flatMap { figure($0, slope: slope) }
        if let playing = clips[played.current.clip] {
            decodeAhead(after: played.current, in: playing, slope: slope)
        }
        for frame in coming {
            if let upcoming = clips[frame.clip] { decodeAhead(after: frame, in: upcoming, slope: slope, including: true) }
        }
        return Shot(current: current, previous: previous, mix: previous == nil ? 1 : played.mix)
    }

    /// Lets go of every decoded frame but those of the shot asked for last: the app is in the background, or the system wants memory back
    /// (26 December 2026). The others are decoded again as they come up.
    public func keepOnlyLast() {
        state.withLock { state in
            let last: Set<Key> = state.last
            state.images = state.images.filter { last.contains($0.key) }
            state.recency.removeAll { !last.contains($0) }
            state.keptBytes = state.images.values.reduce(0) { $0 + $1.bytes }
        }
    }

    /// How many decoded frames are kept.
    var kept: Int { state.withLock { $0.images.count } }

    /// How far the road has gone back under the figure `player` plays, in figure units, as of the last `shot` with a time.
    func road(under player: SceneFigurePlayer) -> Double {
        player.play.withLock { $0.travelled } / table.pixelsPerUnit
    }

    /// The one drawing of the walk of `age` that stands for him in a small still (`SceneStepStill`), on level ground; nil without that walk.
    /// It is a picture by itself: what the moving figure plays goes on as it was.
    func stepStill(_ age: SceneFrameAge) -> SceneDrawnFigure? {
        let name: String = SceneStepStill.clip(age)
        guard let clip = table.clips[name], !clip.frames.isEmpty else { return nil }
        return figure(SceneFramePlayhead.Frame(clip: name, index: SceneStepStill.frame(age, of: clip.frames.count)), slope: 0)
    }

    /// A slope as the frames' key: hundredths of a degree (0 for a slope that is not a finite number).
    static func slopeKey(_ degrees: Double) -> Int {
        guard degrees.isFinite else { return 0 }
        return Int((min(max(degrees, -89), 89) * 100).rounded())
    }

    /// One frame as a drawn figure, decoded and stood on `slope` now if it is not kept.
    private func figure(_ frame: SceneFramePlayhead.Frame, slope: Int) -> SceneDrawnFigure? {
        guard let decoded = decoded(Key(clip: frame.clip, index: frame.index, slope: slope)) else { return nil }
        return SceneDrawnFigure(image: decoded.image, pixelsPerUnit: table.pixelsPerUnit,
                                originPixel: CGPoint(x: decoded.originX, y: decoded.originY))
    }

    private func decoded(_ key: Key) -> Decoded? {
        if let kept = state.withLock({ $0.images[key] }) { return kept }
        guard let decoded = decode(key) else { return nil }
        keep(decoded, for: key)
        return decoded
    }

    /// Decodes the `ahead` frames after `frame` off the main thread (`including` it: the frame itself and the one after, for a
    /// move about to start).
    private func decodeAhead(
        after frame: SceneFramePlayhead.Frame, in clip: SceneFrameTable.Clip, slope: Int, including: Bool = false
    ) {
        let count: Int = clip.frames.count
        guard count > 0 else { return }
        let steps: ClosedRange<Int> = including ? 0...(Self.ahead - 1) : 1...Self.ahead
        for step in steps {
            let key = Key(clip: frame.clip, index: (frame.index + step) % count, slope: slope)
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

    /// The frame's bytes from its clip's file (read mapped, once), decoded by ImageIO into a bitmap now and stood on the key's
    /// slope as the clip's ground says (`SceneFrameGround`); as decoded where the clip has no ground or its pixels cannot be had.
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
        let packed = Decoded(image: image, originX: clip.originX, originY: clip.originY)
        guard let ground = clip.ground, let pixels = Self.pixels(of: image) else { return packed }
        let stood: SceneStoodFrame = ground.stand(
            pixels, originX: clip.originX, originY: clip.originY, slopeDegrees: Double(key.slope) / 100, frame: key.index
        )
        guard let stoodImage = Self.image(of: stood.pixels) else { return packed }
        return Decoded(image: stoodImage, originX: stood.originX, originY: stood.originY)
    }

    /// `image` drawn into sRGB bytes, premultiplied RGBA, rows from the top (`SceneFramePixels`).
    static func pixels(of image: CGImage) -> SceneFramePixels? {
        let width: Int = image.width
        let height: Int = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? SceneFramePixels(width: width, height: height, bytes: bytes) : nil
    }

    /// An image of `pixels` (sRGB, premultiplied RGBA, rows from the top).
    static func image(of pixels: SceneFramePixels) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes: [UInt8] = pixels.bytes
        return bytes.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> CGImage? in
            guard let context = CGContext(
                data: buffer.baseAddress, width: pixels.width, height: pixels.height, bitsPerComponent: 8,
                bytesPerRow: pixels.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return context.makeImage()
        }
    }
}

/// The environment's player, nil by default: each picture keeps its own.
struct SceneFigurePlayerKey: EnvironmentKey {
    static let defaultValue: SceneFigurePlayer? = nil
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

    /// Who plays the drawn frames (`SceneFigurePlayer`), for a host that rebuilds its picture in place and keeps the player across it;
    /// nil, the picture's own. Never one player for two pictures.
    public var sceneFigurePlayer: SceneFigurePlayer? {
        get { self[SceneFigurePlayerKey.self] }
        set { self[SceneFigurePlayerKey.self] = newValue }
    }
}
