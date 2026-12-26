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
/// moves from each glance on (`SceneIdleTimeline`).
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

    /// The most bytes of decoded frames kept (4 bytes a pixel).
    static let budget: Int = 24 << 20
    /// How many frames after the one drawn are decoded ahead.
    static let ahead: Int = 2
    /// How soon before an idle move starts its first frames are decoded (seconds).
    static let prefetch: TimeInterval = 0.5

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
        var playhead = SceneFramePlayhead()
        var glances = SceneIdleGlances()
        var changes = SceneFrameChanges()
        var files: [String: Data] = [:]
        var images: [Key: Decoded] = [:]
        var recency: [Key] = []
        var keptBytes: Int = 0
        var pending: Set<Key> = []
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
    /// dissolving from the clip before; with no time (a still: Reduce Motion, critical heat) or a `freezeAt` (the UI tests'
    /// `-DVFigureAt`), the clip's frame at that time alone (0: its first). An idle state whose composition has a drawn move
    /// (`SceneFrameTable.idleCell(_:age:)`, 2 December 2026) rests on its rest clip and plays its moves from each glance on
    /// (`SceneIdleGlances`, `SceneIdleTimeline`); its still is the rest clip's. Each frame stands on ground rising to the right at
    /// `slopeDegrees` (the figure's slope, `PlaceholderLayout.figureSlopeDegrees`; a downhill below 0). A change of posture plays
    /// its drawn transition where there is one (`SceneFrameChanges`, Three Ages v4, 16 December 2026), cut in and out on level
    /// ground and dissolved on a slope (there the transition and the pose it joins stand differently); none while `travels` (a
    /// focus walk moves the figure along the road). Nil when no clip of the table plays the state or a frame cannot be decoded.
    public func shot(
        _ frameState: SceneFrameState, age: SceneFrameAge, time: TimeInterval?, freezeAt: Double? = nil, slopeDegrees: Double = 0,
        travels: Bool = false
    ) -> Shot? {
        let clips: [String: SceneFrameTable.Clip] = table.clips
        let has: (String) -> Bool = { clips[$0] != nil }
        let cell: SceneIdleCell? = cells[SceneMoves.key(frameState, age: age)]
        guard let name = cell?.rest ?? SceneFrameReels.clip(frameState, age: age, has: has), let clip = clips[name] else {
            return nil
        }
        let rest: SceneFramePlayhead.Reel = .loop(name, fps: clip.fps, count: clip.frames.count)
        let slope: Int = Self.slopeKey(slopeDegrees)
        let played: SceneFramePlayhead.Shot
        let soon: SceneIdleTimeline.Play?
        var changing: SceneFramePlayhead.Frame?
        if let time, freezeAt == nil {
            let shape: (String) -> (fps: Int, count: Int)? = { name in clips[name].map { (fps: $0.fps, count: $0.frames.count) } }
            let advanced: (shot: SceneFramePlayhead.Shot, soon: SceneIdleTimeline.Play?, next: SceneFramePlayhead.Frame?) =
                state.withLock { state in
                    var reel: SceneFramePlayhead.Reel = rest
                    var upcoming: SceneIdleTimeline.Play?
                    let notBefore: TimeInterval = state.playhead.busyUntil ?? -Double.infinity
                    let showing: SceneFrameChanges.Showing = state.changes.show(
                        name, at: time, notBefore: notBefore, travels: travels, shape: shape
                    )
                    switch showing {
                    case .settled:
                        if let cell {
                            let moving: (now: SceneIdleTimeline.Play?, next: SceneIdleTimeline.Play?) = state.glances.play(cell, at: time)
                            if let now = moving.now { reel = .run(now) }
                            if let next = moving.next, next.start - time <= Self.prefetch { upcoming = next }
                        } else {
                            state.glances.leave()
                        }
                    case .holding(let held):
                        state.glances.leave()
                        if let heldClip = clips[held] { reel = .loop(held, fps: heldClip.fps, count: heldClip.frames.count) }
                    case .playing(let play):
                        state.glances.leave()
                        reel = .transition(play, cuts: slope == 0)
                    }
                    var next: SceneFramePlayhead.Frame?
                    if showing != .settled, let coming = state.changes.upcoming(after: time), coming.start - time <= Self.prefetch,
                       let first = coming.frames.first {
                        next = SceneFramePlayhead.Frame(clip: coming.clip, index: first)
                    }
                    return (state.playhead.advance(reel, at: time), upcoming, next)
                }
            played = advanced.shot
            soon = advanced.soon
            changing = advanced.next
        } else {
            let at: TimeInterval = time == nil && freezeAt == nil ? 0 : (freezeAt ?? time ?? 0)
            played = SceneFramePlayhead.Shot(current: rest.frame(at: at), previous: nil, mix: 1)
            soon = nil
        }
        guard let current = figure(played.current, slope: slope) else { return nil }
        let previous: SceneDrawnFigure? = played.previous.flatMap { figure($0, slope: slope) }
        if let playing = clips[played.current.clip] {
            decodeAhead(after: played.current, in: playing, slope: slope)
        }
        if let changing, let upcoming = clips[changing.clip] {
            decodeAhead(after: changing, in: upcoming, slope: slope, including: true)
        }
        if let soon, let first = soon.frames.first, let upcoming = clips[soon.clip] {
            decodeAhead(after: SceneFramePlayhead.Frame(clip: soon.clip, index: first), in: upcoming, slope: slope, including: true)
        }
        return Shot(current: current, previous: previous, mix: previous == nil ? 1 : played.mix)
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
