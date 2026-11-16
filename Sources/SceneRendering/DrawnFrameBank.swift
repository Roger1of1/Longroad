import CoreGraphics
import FigureRig
import Foundation
import ImageIO
import Synchronization

/// The child's drawn frames (D-UI-21's prototype, 16 November 2026): the bank `tools/figure-frames/pack/pack_bank.py` writes into
/// `Resources/DrawnFrames/reference/` (`drawn-reference.json`, read by FigureRig's `FigureFrameBank`, and one image with alpha per
/// drawing), and its drawings decoded on demand.
///
/// - **Read once**, on first use (`reference`): only when the drawn figure is switched on (`sceneFigureFrames`), so a build with
///   it off never touches the bank. A manifest that is missing or unreadable, a body other than the reference, or a drawing whose
///   file is not in the bundle leaves `reference` nil: the rig draws, silently, and one line on the console says why.
/// - **Decoded on demand, never the whole bank**: a drawing is decoded the first time it is asked for (on the caller's thread;
///   a drawing of the prototype is about 190 x 420 pixels), and the next `lookahead` drawings of its clip, then of the clip after
///   it, are decoded ahead off the main thread. At most `capacity` decoded drawings are kept (about 0.3 MB each), the least
///   recently asked for let go first. A drawing that cannot be decoded is drawn by the rig (that frame), and said once.
/// - Where it goes is the bank's (`frame(_:)`: the drawing's box in its canvas about the anchor, and the canvas's pixels per
///   figure unit); `WatercolorFigure` draws it.
final class DrawnFrameBank: Sendable {
    /// The bank's manifest and the folder it is in (Xcode copies a package's processed resources flat into its bundle; the
    /// folder is looked in too).
    static let manifestName = "drawn-reference"
    static let folder = "DrawnFrames/reference"
    /// The body the bank draws.
    static let body = "reference"
    /// Decoded drawings kept: the one on screen, the ones decoded ahead, a few shown before.
    static let capacity = 8
    /// Drawings decoded ahead of the one asked for.
    static let lookahead = 3

    /// The child's bank, read on first use; nil when it cannot be (the rig draws).
    static let reference: DrawnFrameBank? = load()

    let schedule: FigureFrameSchedule
    /// Each clip's drawings' files, in the bank's order.
    private let urls: [[URL]]
    private let state = Mutex<State>(State())

    /// A decoded drawing (`CGImage` is passed between threads in this box only).
    final class Decoded: @unchecked Sendable {
        let image: CGImage

        init(_ image: CGImage) {
            self.image = image
        }
    }

    private struct State {
        /// The decoded drawings, the most recently asked for last.
        var images: [(drawing: FigureFrameSchedule.Drawing, decoded: Decoded)] = []
        /// Being decoded ahead now.
        var decoding: Set<FigureFrameSchedule.Drawing> = []
        /// Could not be decoded (said once).
        var failed: Set<FigureFrameSchedule.Drawing> = []
    }

    init(schedule: FigureFrameSchedule, urls: [[URL]]) {
        self.schedule = schedule
        self.urls = urls
    }

    /// The bank in `bundle` (the package's resources by default), or nil with the reason printed once.
    static func load(from bundle: Bundle = .module) -> DrawnFrameBank? {
        switch read(from: bundle) {
        case .success(let bank):
            return bank
        case .failure(let problem):
            print("[drawn-frames] the bank cannot be used, the rig draws the figure: \(problem.why)")
            return nil
        }
    }

    /// Why a bank cannot be used.
    struct Problem: Error, Equatable {
        let why: String
    }

    /// The bank in `bundle` (the package's resources by default), or why it cannot be used.
    static func read(from bundle: Bundle = .module) -> Result<DrawnFrameBank, Problem> {
        guard let manifest = url(of: manifestName + ".json", in: bundle) else {
            return .failure(Problem(why: "\(manifestName).json is not in the bundle"))
        }
        let data: Data
        do {
            data = try Data(contentsOf: manifest)
        } catch {
            return .failure(Problem(why: "\(manifestName).json cannot be read: \(error)"))
        }
        let bank: FigureFrameBank
        do {
            bank = try FigureFrameBank(json: data)
        } catch {
            return .failure(Problem(why: "\(error)"))
        }
        guard bank.body == body else { return .failure(Problem(why: "the bank draws \(bank.body), not \(body)")) }
        var urls: [[URL]] = []
        for clip in bank.clips {
            var files: [URL] = []
            for drawing in clip.drawings {
                guard let found = url(of: drawing.file, in: bundle) else {
                    return .failure(Problem(why: "\(drawing.file) (clip \(clip.name)) is not in the bundle"))
                }
                files.append(found)
            }
            urls.append(files)
        }
        return .success(DrawnFrameBank(schedule: FigureFrameSchedule(bank: bank), urls: urls))
    }

    /// A file of the bank in `bundle`: at the bundle's top (Xcode's processed resources), or in the bank's folder.
    static func url(of file: String, in bundle: Bundle) -> URL? {
        let name: String = (file as NSString).deletingPathExtension
        let ext: String = (file as NSString).pathExtension
        return bundle.url(forResource: name, withExtension: ext) ?? bundle.url(forResource: name, withExtension: ext, subdirectory: folder)
    }

    /// `drawing` ready to draw, or nil when it cannot be decoded (the rig draws this frame). Decodes it now when it is not kept,
    /// and the next few ahead off the main thread.
    func frame(_ drawing: FigureFrameSchedule.Drawing) -> DrawnFigureFrame? {
        let clips: [FigureFrameBank.Clip] = schedule.bank.clips
        guard clips.indices.contains(drawing.clip), clips[drawing.clip].drawings.indices.contains(drawing.index) else { return nil }
        let decoded: Decoded? = kept(drawing) ?? decodeNow(drawing)
        decodeAhead(of: drawing)
        guard let decoded else { return nil }
        let clip: FigureFrameBank.Clip = clips[drawing.clip]
        let box: FigureFrameBank.Drawing = clip.drawings[drawing.index]
        let rect = CGRect(
            x: Double(box.x) - clip.anchorX, y: Double(box.y) - clip.anchorY, width: Double(box.width), height: Double(box.height)
        )
        return DrawnFigureFrame(image: decoded.image, rect: rect, pixelsPerUnit: clip.pixelsPerUnit)
    }

    /// The kept decoded drawing, made the most recently asked for; nil when it is not kept.
    private func kept(_ drawing: FigureFrameSchedule.Drawing) -> Decoded? {
        state.withLock { s -> Decoded? in
            guard let index = s.images.firstIndex(where: { $0.drawing == drawing }) else { return nil }
            let entry = s.images.remove(at: index)
            s.images.append(entry)
            return entry.decoded
        }
    }

    /// Decodes `drawing` on this thread and keeps it; nil (said once) when it cannot be.
    private func decodeNow(_ drawing: FigureFrameSchedule.Drawing) -> Decoded? {
        let failed: Bool = state.withLock { s -> Bool in s.failed.contains(drawing) }
        guard !failed else { return nil }
        let decoded: Decoded? = Self.decode(urls[drawing.clip][drawing.index])
        keep(decoded, for: drawing)
        return decoded
    }

    /// Keeps a decoded drawing (the least recently asked for let go past `capacity`), or marks it failed.
    private func keep(_ decoded: Decoded?, for drawing: FigureFrameSchedule.Drawing) {
        let file: String = urls[drawing.clip][drawing.index].lastPathComponent
        let first: Bool = state.withLock { s -> Bool in
            s.decoding.remove(drawing)
            guard let decoded else { return s.failed.insert(drawing).inserted }
            s.images.removeAll { $0.drawing == drawing }
            s.images.append((drawing, decoded))
            if s.images.count > Self.capacity { s.images.removeFirst(s.images.count - Self.capacity) }
            return false
        }
        if first { print("[drawn-frames] \(file) cannot be decoded; the rig draws its frames") }
    }

    /// Decodes the next `lookahead` drawings after `drawing` (round a loop; then into the next clip) off the main thread.
    private func decodeAhead(of drawing: FigureFrameSchedule.Drawing) {
        let wanted: [FigureFrameSchedule.Drawing] = Self.ahead(of: drawing, in: schedule.bank, count: Self.lookahead)
        let start: [FigureFrameSchedule.Drawing] = state.withLock { s -> [FigureFrameSchedule.Drawing] in
            let needed: [FigureFrameSchedule.Drawing] = wanted.filter { next in
                !s.decoding.contains(next) && !s.failed.contains(next) && !s.images.contains { $0.drawing == next }
            }
            s.decoding.formUnion(needed)
            return needed
        }
        guard !start.isEmpty else { return }
        let files: [URL] = start.map { urls[$0.clip][$0.index] }
        Task.detached(priority: .utility) { [self] in
            for (next, file) in zip(start, files) {
                keep(Self.decode(file), for: next)
            }
        }
    }

    /// The `count` drawings after `drawing`: on in its clip, round it when it loops, else on into the next clips.
    static func ahead(of drawing: FigureFrameSchedule.Drawing, in bank: FigureFrameBank, count: Int) -> [FigureFrameSchedule.Drawing] {
        var out: [FigureFrameSchedule.Drawing] = []
        var clip: Int = drawing.clip, index: Int = drawing.index
        while out.count < count, bank.clips.indices.contains(clip) {
            let drawings: Int = bank.clips[clip].drawings.count
            index += 1
            if index >= drawings {
                if bank.clips[clip].loops {
                    index = 0
                } else {
                    clip += 1
                    index = 0
                    guard bank.clips.indices.contains(clip) else { break }
                }
            }
            let next = FigureFrameSchedule.Drawing(clip: clip, index: index)
            if next == drawing || out.contains(next) { break }
            out.append(next)
        }
        return out
    }

    /// The image at `url`, decoded now (not on its first draw), or nil.
    static func decode(_ url: URL) -> Decoded? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceShouldCacheImmediately: true]
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary) else { return nil }
        return Decoded(image)
    }
}

/// A drawn frame to draw (`WatercolorFigure`): the image, its rect in the bank's canvas pixels about the anchor (figure space's
/// origin, the ground point: the anchor at 0, 0), and the canvas's pixels per figure unit.
struct DrawnFigureFrame {
    let image: CGImage
    let rect: CGRect
    let pixelsPerUnit: Double
}
