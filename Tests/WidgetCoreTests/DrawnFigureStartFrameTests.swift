import Foundation
import Testing
@testable import WidgetCore

/// A drawn widget's cold start (27 November 2026; Roger, TestFlight 2171.2 on his iPhone 17 Pro: both drawn widgets showed their
/// picture at once, then stood still for a long, unpredictable while, and jumped to another pose when they began to move): one
/// second of the still, not eight, and the still the clip's own first frame (`DrawnFigureStartFrame`), the frame both open lanes
/// draw at the moving entry's date, in the font of the lane that holds it as its own. Foundation only, so it runs on Linux
/// (tools/linux-check/Package.swift.linux); tools/widget-bake/tests/test_widget_bake.py checks the fonts' side (`InstalledFirstFrames`).
@Suite("Drawn figure prototype: a cold start's one second and its first frame")
struct DrawnFigureStartFrameTests {

    /// 15:30 UTC on 24 November 2026 (07:30 in Seattle).
    private let now = Date(timeIntervalSince1970: 1_795_534_200)

    @Test("the still lasts one second: the moving copy follows a second after the first entry (or now, when later), unless the next entry comes sooner; a still no moving entry follows draws the frame due a second after its own date")
    func oneSecond() {
        let timeline = DrawnFigureTimeline.self
        #expect(timeline.warmUp == 1)
        #expect(timeline.movingFrom(first: now, next: nil, now: now) == now.addingTimeInterval(1))
        #expect(timeline.movingFrom(first: now.addingTimeInterval(-2), next: now.addingTimeInterval(3), now: now) == now.addingTimeInterval(1))
        #expect(timeline.movingFrom(first: now.addingTimeInterval(0.4), next: nil, now: now) == now.addingTimeInterval(1.4))
        #expect(timeline.movingFrom(first: now, next: now.addingTimeInterval(0.5), now: now) == nil, "the next entry moves anyway")
        #expect(timeline.movingFrom(first: now, next: now.addingTimeInterval(1), now: now) == nil)
        // The first frame's date: the moving entry's, else (the placeholder, the gallery's snapshot) a second after its own.
        let moving: Date = now.addingTimeInterval(1)
        #expect(timeline.firstFrameDate(entry: now, movesAt: moving) == moving)
        #expect(timeline.firstFrameDate(entry: now, movesAt: nil) == now.addingTimeInterval(timeline.warmUp))
    }

    @Test("the first frame is the frame due at the moving entry's date, in the font of the lane whose own frame it is; at that moment the two open lanes are that lane and the next, and both draw it; the text's seconds pair draws a lane's own frame for every clip length")
    func firstFrameIsWhatTheLanesDraw() throws {
        typealias Lanes = DrawnFigureSequenceLanes
        // The sequences' 10 and 6 s, a loop's 2, and the 3 s of the older man's walk to come (a drawn pack, 28 November 2026).
        let clips: [DrawnFigureLoops.Clip] = [
            Self.clip(seconds: 10, name: "A"), Self.clip(seconds: 6, name: "B"), Self.clip(seconds: 2, name: "W"),
            Self.clip(seconds: 3, name: "O"),
        ]
        for clip in clips {
            // Moving dates over three whole clips and across the seconds field's wrap, at fractions of a frame well inside it
            // (at a frame's very edge the lanes and the frame due may round apart by one frame: the frame due, give or take).
            let inside: [Double] = [0.023, 0.047, 0.071]
            for step in 0..<(clip.lanes * 3 + 7) {
                let offset: Double = Double(step) / Double(clip.fps) + inside[step % inside.count]
                let moving = Date(timeIntervalSince1970: now.timeIntervalSince1970 + 1 + offset)
                let reference: Date = Lanes.reference(for: moving)
                let start = try #require(clip.startFrame(at: moving))
                let due: Int = Lanes.frameDue(fps: clip.fps, seconds: clip.seconds, at: moving, reference: reference)
                #expect(start.frame == due, "\(clip.seconds) s, step \(step)")
                #expect(start.font == clip.fonts[due], "\(clip.seconds) s, step \(step)")
                let open: [Int] = (0..<clip.lanes).filter {
                    Lanes.isOpen(lane: $0, fps: clip.fps, seconds: clip.seconds, at: moving, reference: reference)
                }
                #expect(open == [due, (due + 1) % clip.lanes].sorted(), "\(clip.seconds) s, step \(step): \(open)")
                #expect(open.count == DrawnFigureStartFrame.copies, "the still lays as many copies as lanes are open")
                for lane in open {
                    #expect(Lanes.frameDrawn(lane: lane, fps: clip.fps, seconds: clip.seconds, at: moving, reference: reference) == due)
                }
                // Lane `due` draws it as its own frame: the seconds value its picture timer shows is 0 mod L, as the text's is.
                let dates = Lanes.dates(lane: due, fps: clip.fps, reference: reference)
                let shown: Int = Lanes.secondsShown(at: moving, countingFrom: dates.picture)
                #expect(shown % clip.seconds == 0, "\(clip.seconds) s, step \(step): \(shown)")
                #expect(Lanes.picture(forSecondsValue: shown, seconds: clip.seconds) == 1)
            }
            let pair = Int(String(DrawnFigureStartFrame.text.suffix(2)))
            #expect(pair == 0 && DrawnFigureStartFrame.text.contains(":"), "the text ends in a timer's seconds pair")
            #expect(Lanes.picture(forSecondsValue: try #require(pair), seconds: clip.seconds) == 1, "its own frame")
            #expect(Lanes.frames(lane: 7, fps: clip.fps, seconds: clip.seconds)[1] == 7)
        }
    }

    @Test("the switch is the next frame and nothing else: from the first frame's date the clip runs on frame by frame with no jump; a moving entry just past a UTC midnight counts from that day, as its lanes do")
    func noJump() throws {
        typealias Lanes = DrawnFigureSequenceLanes
        let clip = Self.clip(seconds: 10, name: "A")
        let moving: Date = now.addingTimeInterval(1)
        let start = try #require(clip.startFrame(at: moving))
        var last: Int = start.frame
        for tick in 1...30 {
            let later = Date(timeIntervalSince1970: moving.timeIntervalSince1970 + Double(tick) * 0.05)
            let due: Int = Lanes.frameDue(fps: clip.fps, seconds: clip.seconds, at: later, reference: Lanes.reference(for: moving))
            #expect(due == last || due == (last + 1) % clip.lanes, "tick \(tick): \(last) then \(due)")
            last = due
        }
        // A still dated before midnight whose moving copy lands after it: the frame is the moving entry's, from its own day.
        let midnight = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400 + 86_400)
        let after: Date = midnight.addingTimeInterval(0.55)
        let frame = try #require(clip.startFrame(at: after)).frame
        #expect(frame == Lanes.frameDue(fps: clip.fps, seconds: clip.seconds, at: after, reference: Lanes.reference(for: after)))
        #expect(Lanes.reference(for: after) != Lanes.reference(for: after.addingTimeInterval(-1)))
    }

    @Test("a clip that cannot be played has no first frame")
    func unusable() {
        let good = Self.clip(seconds: 10, name: "A")
        let noPulse = DrawnFigureLoops.Clip(
            fps: good.fps, seconds: good.seconds, lanes: good.lanes, frames: good.frames, widthPx: good.widthPx,
            heightPx: good.heightPx, pxPerUnit: good.pxPerUnit, originPx: good.originPx, fonts: good.fonts, files: good.files,
            pulseFont: nil, pulseFile: nil
        )
        let short = DrawnFigureLoops.Clip(
            fps: good.fps, seconds: good.seconds, lanes: good.lanes, frames: good.frames, widthPx: good.widthPx,
            heightPx: good.heightPx, pxPerUnit: good.pxPerUnit, originPx: good.originPx, fonts: Array(good.fonts.prefix(10)),
            files: good.files, pulseFont: good.pulseFont, pulseFile: good.pulseFile
        )
        #expect(noPulse.startFrame(at: now) == nil)
        #expect(short.startFrame(at: now) == nil)
    }

    @Test("the clip a cold start draws the first frame of is the one the moving entry plays when every font is there: a drawing's sequence where the table has one, else its loop; the motion test's sequence A, else the walk")
    func startClip() throws {
        let a = Self.clip(seconds: 10, name: "A")
        let b = Self.clip(seconds: 6, name: "B")
        var loops: [String: DrawnFigureLoops.Clip] = [:]
        for name in DrawnFigureLoopName.allCases {
            loops[name.rawValue] = Self.clip(seconds: 2, name: name.rawValue)
        }
        let full = DrawnFigureLoops(loops: loops, sequences: ["walkStopStretch": a, "tiredYawn": b])
        let bare = DrawnFigureLoops(loops: loops)
        for drawing in DrawnFigureDrawing.allCases {
            let expected: DrawnFigureLoops.Clip? = switch drawing.sequence {
            case .walkStopStretch?: a
            case .tiredYawn?: b
            case nil: loops[drawing.loop.rawValue]
            }
            #expect(full.startClip(for: drawing) == expected, "\(drawing)")
            #expect(bare.startClip(for: drawing) == loops[drawing.loop.rawValue], "\(drawing)")
            // What the moving entry plays with every font registered.
            let decision = DrawnFigureMotion.resolve(
                .play(drawing.loop), drawing: drawing,
                sequence: full.availability(drawing.sequence ?? .walkStopStretch) { _ in true }, loop: .ready
            )
            let played: DrawnFigureLoops.Clip? = switch decision {
            case .playSequence(let name): full.sequence(name)
            case .play(let name): full.loop(name)
            // A drawing's decision never plays a pack (28 November 2026: packs are chosen by `DrawnFigurePlays` before it).
            case .playPack, .playCycle, .still: nil
            }
            #expect(played == full.startClip(for: drawing), "\(drawing)")
        }
        #expect(DrawnFigureLoops(loops: [:]).startClip(for: .walking) == nil)
        #expect(DrawnFigureLoops(version: 1, loops: loops).startClip(for: .seated) == nil)
        #expect(full.motionTestTile == a && bare.motionTestTile == loops["walk"])
    }

    @Test("the bundled table: every drawing's first frame and the motion test's name a font of the clip that plays, bundled beside it")
    func bundledTable() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        let moving: Date = now.addingTimeInterval(DrawnFigureTimeline.warmUp)
        var clips: [DrawnFigureLoops.Clip] = try DrawnFigureDrawing.allCases.map { try #require(table.startClip(for: $0), "\($0)") }
        clips.append(try #require(table.motionTestTile))
        #expect(table.startClip(for: .walking) == table.loop(.walk), "the walk is its own loop since 25 December 2026")
        #expect(table.startClip(for: .standing) == table.sequence(.walkStopStretch))
        #expect(table.startClip(for: .seatedYawn) == table.sequence(.tiredYawn))
        #expect(table.startClip(for: .knees) == table.loop(.knees))
        for clip in clips {
            let start = try #require(clip.startFrame(at: moving))
            #expect(clip.fonts.contains(start.font))
            let file: String = clip.files[start.frame]
            #expect(file == start.font + ".ttf", "\(file)")
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
        }
    }

    /// Every still of the drawn widget that stays (Reduce Motion, Always-On, "Moving widget" off) is the clip's first frame, the pose
    /// each clip was chosen to begin with, and not whichever frame the entry's hour falls on (25 December 2026, D-UI-25,
    /// `DrawnFigureTimeline.heldFrameDate`).
    @Test("a still that stays is frame 0 of whatever clip or cycle the entry would play, at any time of day")
    func heldFrame() throws {
        let table = try DrawnFigureLoops.decode(
            Data(contentsOf: Self.root.appendingPathComponent("Widget/DrawnFigure/drawn-loops.json"))
        )
        let clips: [DrawnFigureLoops.Clip] = DrawnFigureDrawing.allCases.compactMap { table.startClip(for: $0) }
            + table.packs.compactMap { table.clip($0) }
        let cycles: [DrawnFigureCycle] = table.cyclePacks.compactMap { table.cycle($0) }
        #expect(clips.count > 6 && !cycles.isEmpty)
        for seconds in stride(from: 0.0, through: 86_400, by: 4_999.7) {
            let entry: Date = now.addingTimeInterval(seconds)
            let held: Date = DrawnFigureTimeline.heldFrameDate(entry: entry)
            for clip in clips { #expect(clip.startFrame(at: held)?.frame == 0) }
            for cycle in cycles { #expect(cycle.startFrame(at: held)?.frame == 0) }
        }
        // Not so at the entry's own time, or the rule would say nothing.
        #expect(clips.contains { $0.startFrame(at: now.addingTimeInterval(0.7))?.frame != 0 })
    }

    // MARK: - Helpers

    private static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A relay clip of `seconds` at 10 fps as the bake writes one, its fonts named after `name`.
    private static func clip(seconds: Int, name: String) -> DrawnFigureLoops.Clip {
        let lanes: Int = 10 * seconds
        let fonts: [String] = (0..<lanes).map { "LRDrawnTest\(name)\($0)-Regular" }
        return DrawnFigureLoops.Clip(
            fps: 10, seconds: seconds, lanes: lanes, frames: lanes, widthPx: 130, heightPx: 244, pxPerUnit: 0.157192,
            originPx: [52.1, 239.2], fonts: fonts, files: fonts.map { $0 + ".ttf" }, pulseFont: "LRDrawnPulse\(seconds)-Regular",
            pulseFile: "LRDrawnPulse\(seconds)-Regular.ttf"
        )
    }
}
