import Foundation

/// A bank of drawn frames for one body (D-UI-21, the figure as drawn frames; the prototype of 16 November 2026): whole drawings of
/// the figure, made by a model from the illustrator's originals and registered to the rig's blocking, that are shown instead of the
/// rig's parts while the stage plays the clips they stand for. The rig still decides when (posture, bridging, beats); the drawings
/// decide what the figure looks like then (`FigureFrameSchedule`).
///
/// The manifest (format `longroad-drawn-frames`, version 1) is written by `tools/figure-frames/pack/pack_bank.py` from ingested
/// clips (`tools/figure-frames/ingest/`) and read here; SceneRendering bundles it with its drawings
/// (`Resources/DrawnFrames/<body>/`). A clip of the bank stands for one clip of the rig (`rigClip`) over a span of that clip's own
/// time (`from` to `to`, seconds), and holds its drawings in one of two ways:
/// - **at a rate** (`rate`, drawings a second): drawing i from `from + i / rate`, each held the same number of display frames.
///   The rate must divide the display's `displayRate` (30, Roger's cap), so each drawing is held a whole number of frames: 15 a
///   second for an action (each drawing two frames), 10 for a hold (three). 12, which hand-drawn animation often uses, would
///   alternate two and three frames and judder; it is refused.
/// - **pose to pose** (no `rate`): each drawing has its own time `t` and is held until the next one's (the last until `to`), the
///   first at `from`. The key drawings of 16 November 2026 are such a bank.
///
/// A clip that `loops` stands for a held loop of the rig (the resting seat): it is played by how long the hold has been on, round
/// and round its span. One that does not is shown only while its rig clip's own time is inside the span. Times are in whole
/// display frames (1/30 s): the packer writes them so, and the reader refuses a time more than a hundredth of a frame off.
///
/// Each clip's drawings share one canvas (the ingest's cell, `canvasWidth` by `canvasHeight` pixels) in which `anchorX`, `anchorY`
/// is figure space's origin, the ground point the rig's pose is placed from (FigureRig's `FigureOrigin`: the pose source puts it on
/// the scene's ground line), and `pixelsPerUnit` is the canvas's pixels per figure unit (one PSD pixel). A drawing is stored
/// cropped to its own box in the canvas (`x`, `y`, `width`, `height`), as an image with alpha in a file of its own (`file`), so a
/// renderer decodes only the drawings it shows.
///
/// Pure data on Foundation, read strictly (unknown keys, a rate that does not divide 30, times off the display's frames, drawings
/// out of order or outside the canvas are refused, as `FigurePostures` refuses a bad manifest), and tested on Linux.
public struct FigureFrameBank: Sendable, Equatable {
    /// The value of `format`.
    public static let format = "longroad-drawn-frames"
    /// The newest version this reader reads.
    public static let version = 1
    /// The display's frames a second (Roger's cap on the picture, never changed): every drawing is held a whole number of them.
    public static let displayRate = 30

    /// One drawing: its file, where its cropped box lies in the clip's canvas (pixels), and, pose to pose, its own time.
    public struct Drawing: Sendable, Equatable {
        /// The image's file name in the bank's folder (`.webp` or `.png`, an image with alpha).
        public var file: String
        /// Its box in the canvas (pixels, from the canvas's top left).
        public var x: Int
        public var y: Int
        public var width: Int
        public var height: Int
        /// Pose to pose: the rig clip's own time (s) from which it shows. Nil in a clip at a rate.
        public var time: Double?

        public init(file: String, x: Int, y: Int, width: Int, height: Int, time: Double? = nil) {
            self.file = file
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.time = time
        }
    }

    /// One clip of the bank: the rig clip it stands for, the span of that clip's time it covers, how its drawings are held, and
    /// its canvas.
    public struct Clip: Sendable, Equatable {
        /// lower_snake_case (`down`, `rest`, `up`).
        public var name: String
        /// The rig clip it stands for (`sit_ground_down`).
        public var rigClip: String
        /// The span of the rig clip's own time it covers (s): `from` inclusive, `to` exclusive. A loop's span is its length.
        public var from: Double
        public var to: Double
        /// Whether it stands for a held loop, played by how long the hold has been on.
        public var loops: Bool
        /// Drawings a second (a divisor of `displayRate`), or nil: pose to pose, each drawing at its own time.
        public var rate: Int?
        /// The canvas (pixels) every drawing of the clip is cut from.
        public var canvasWidth: Int
        public var canvasHeight: Int
        /// Figure space's origin in the canvas (pixels): the ground point the figure stands or sits on.
        public var anchorX: Double
        public var anchorY: Double
        /// The canvas's pixels per figure unit (one PSD pixel; the reference child is 1168 units tall).
        public var pixelsPerUnit: Double
        public var drawings: [Drawing]

        public init(
            name: String, rigClip: String, from: Double, to: Double, loops: Bool, rate: Int?, canvasWidth: Int, canvasHeight: Int,
            anchorX: Double, anchorY: Double, pixelsPerUnit: Double, drawings: [Drawing]
        ) {
            self.name = name
            self.rigClip = rigClip
            self.from = from
            self.to = to
            self.loops = loops
            self.rate = rate
            self.canvasWidth = canvasWidth
            self.canvasHeight = canvasHeight
            self.anchorX = anchorX
            self.anchorY = anchorY
            self.pixelsPerUnit = pixelsPerUnit
            self.drawings = drawings
        }

        /// How many display frames each drawing is held at the clip's rate (`displayRate / rate`), or nil pose to pose.
        public var framesPerDrawing: Int? {
            rate.map { FigureFrameBank.displayRate / $0 }
        }
    }

    /// The body it draws (`reference`, the child).
    public var body: String
    public var clips: [Clip]

    public init(body: String, clips: [Clip]) {
        self.body = body
        self.clips = clips
    }

    /// The clip standing for the rig clip `name`, or nil.
    public func clip(standingFor name: String) -> Int? {
        clips.firstIndex { $0.rigClip == name }
    }

    /// The problems that keep a bank from being read.
    public struct FormatError: Error, Sendable, Equatable, CustomStringConvertible {
        public var problems: [String]
        public var description: String { "drawn frames: \(problems.joined(separator: "; "))" }
    }

    /// Reads a manifest, checking every entry: the format and version, a body, clips with unique names and rig clips, a span that
    /// is not empty, a rate that divides `displayRate` (or none), times on the display's frames, drawings in order (pose to pose,
    /// the first at `from`, each at least one frame after the one before and before `to`; at a rate, exactly as many as the span
    /// holds), boxes inside the canvas, the anchor and the scale finite and positive. Unknown keys are refused.
    public init(json data: Data) throws {
        let tree: FigureClip.Value
        do {
            tree = try JSONDecoder().decode(FigureClip.Value.self, from: data)
        } catch {
            throw FormatError(problems: ["\(error)"])
        }
        guard let o = tree.object else { throw FormatError(problems: ["not an object"]) }
        var problems: [String] = Self.unknown(o, ["$schema", "format", "version", "note", "body", "displayRate", "source", "clips"], "bank")
        if o["format"]?.string != Self.format { problems.append("format must be \"\(Self.format)\"") }
        if o["version"]?.number != Double(Self.version) { problems.append("version must be \(Self.version)") }
        if let rate = o["displayRate"], rate.number != Double(Self.displayRate) {
            problems.append("displayRate must be \(Self.displayRate) (the picture's cap)")
        }
        let body: String = o["body"]?.string ?? ""
        if !Self.isName(body) { problems.append("body: the body's id (reference for the child)") }
        var clips: [Clip] = []
        for (index, value) in (o["clips"]?.array ?? []).enumerated() {
            let at = "clips[\(index)]"
            guard let c = value.object else {
                problems.append("\(at): an object")
                continue
            }
            if let clip = Self.clip(c, at: at, problems: &problems) { clips.append(clip) }
        }
        if o["clips"]?.array == nil { problems.append("clips: a list") }
        let names: [String] = clips.map(\.name), rigClips: [String] = clips.map(\.rigClip)
        if Set(names).count != names.count { problems.append("clips: two clips of one name") }
        if Set(rigClips).count != rigClips.count { problems.append("clips: two clips stand for one rig clip") }
        if !problems.isEmpty { throw FormatError(problems: problems) }
        self.init(body: body, clips: clips)
    }

    /// The problems of an object's keys that are not among `keys`.
    private static func unknown(_ object: [String: FigureClip.Value], _ keys: [String], _ at: String) -> [String] {
        object.keys.sorted().filter { !keys.contains($0) }.map { "\(at): unknown key \"\($0)\"" }
    }

    /// One clip of a manifest, or nil (its problems added).
    private static func clip(_ c: [String: FigureClip.Value], at: String, problems: inout [String]) -> Clip? {
        let before: Int = problems.count
        problems += unknown(c, ["name", "note", "rigClip", "from", "to", "loops", "rate", "canvas", "anchor", "pixelsPerUnit", "drawings", "source"], at)
        let name: String = c["name"]?.string ?? ""
        let rigClip: String = c["rigClip"]?.string ?? ""
        if !isName(name) { problems.append("\(at).name: lower_snake_case") }
        if !isName(rigClip) { problems.append("\(at).rigClip: the rig clip it stands for") }
        let from: Double = c["from"]?.number ?? .nan
        let to: Double = c["to"]?.number ?? .nan
        if !(from.isFinite && to.isFinite && from >= 0 && to > from) { problems.append("\(at): from >= 0 and to > from (s)") }
        if from.isFinite && !onFrame(from) { problems.append("\(at).from: on the display's frames (1/\(displayRate) s)") }
        if to.isFinite && !onFrame(to) { problems.append("\(at).to: on the display's frames (1/\(displayRate) s)") }
        let loops: Bool = c["loops"]?.bool ?? false
        if let l = c["loops"], l.bool == nil { problems.append("\(at).loops: true or false") }
        var rate: Int? = nil
        if let r = c["rate"], r != .null {
            let n: Double = r.number ?? .nan
            if n.isFinite, n >= 1, n == n.rounded(), displayRate % Int(n) == 0 {
                rate = Int(n)
            } else {
                problems.append("\(at).rate: drawings a second that divide \(displayRate) (15 for an action, 10 for a hold; not 12)")
            }
        }
        let canvas: [Double] = (c["canvas"]?.array ?? []).compactMap(\.number)
        let anchor: [Double] = (c["anchor"]?.array ?? []).compactMap(\.number)
        let scale: Double = c["pixelsPerUnit"]?.number ?? .nan
        let size: (w: Int, h: Int)? = canvas.count == 2 && canvas.allSatisfy({ $0 >= 1 && $0 == $0.rounded() && $0 < 100_000 })
            ? (Int(canvas[0]), Int(canvas[1])) : nil
        if size == nil { problems.append("\(at).canvas: [width, height] (whole pixels)") }
        if !(anchor.count == 2 && anchor.allSatisfy(\.isFinite)) { problems.append("\(at).anchor: [x, y] (pixels)") }
        if !(scale.isFinite && scale > 0) { problems.append("\(at).pixelsPerUnit: > 0") }
        var drawings: [Drawing] = []
        for (k, value) in (c["drawings"]?.array ?? []).enumerated() {
            let where_ = "\(at).drawings[\(k)]"
            guard let d = value.object else {
                problems.append("\(where_): an object { file, at, size, t? }")
                continue
            }
            problems += unknown(d, ["file", "at", "size", "t", "source"], where_)
            let file: String = d["file"]?.string ?? ""
            let place: [Double] = (d["at"]?.array ?? []).compactMap(\.number)
            let box: [Double] = (d["size"]?.array ?? []).compactMap(\.number)
            let time: Double? = d["t"]?.number
            if !isFile(file) { problems.append("\(where_).file: a file name (.webp or .png)") }
            guard place.count == 2, box.count == 2, (place + box).allSatisfy({ $0 == $0.rounded() && abs($0) < 100_000 }),
                  box.allSatisfy({ $0 >= 1 }) else {
                problems.append("\(where_): at [x, y] and size [width, height] in whole pixels")
                continue
            }
            let drawing = Drawing(file: file, x: Int(place[0]), y: Int(place[1]), width: Int(box[0]), height: Int(box[1]), time: time)
            if let size, drawing.x < 0 || drawing.y < 0 || drawing.x + drawing.width > size.w || drawing.y + drawing.height > size.h {
                problems.append("\(where_): its box lies outside the canvas")
            }
            if rate != nil && d["t"] != nil { problems.append("\(where_).t: a clip at a rate times its drawings by the rate") }
            if rate == nil && c["rate"].map({ $0 == .null }) ?? true {
                if let time, time.isFinite {
                    if !onFrame(time) { problems.append("\(where_).t: on the display's frames (1/\(displayRate) s)") }
                } else {
                    problems.append("\(where_).t: pose to pose, each drawing's own time (s)")
                }
            }
            drawings.append(drawing)
        }
        if drawings.isEmpty { problems.append("\(at).drawings: at least one") }
        if let rate, from.isFinite, to.isFinite, !drawings.isEmpty {
            let span: Int = frames(to) - frames(from), each: Int = displayRate / rate
            if span != drawings.count * each {
                problems.append("\(at): \(drawings.count) drawings at \(rate) a second span \(drawings.count * each) frames, not \(span)")
            }
        }
        if rate == nil, from.isFinite, to.isFinite {
            let starts: [Int] = drawings.compactMap { $0.time.map(frames) }
            if starts.count == drawings.count, let first = starts.first {
                if first != frames(from) { problems.append("\(at).drawings[0].t: the first drawing shows from `from`") }
                if zip(starts, starts.dropFirst()).contains(where: { $0 >= $1 }) {
                    problems.append("\(at).drawings: each a frame or more after the one before")
                }
                if let last = starts.last, last >= frames(to) { problems.append("\(at).drawings: every one before `to`") }
            }
        }
        guard problems.count == before, let size else { return nil }
        return Clip(
            name: name, rigClip: rigClip, from: from, to: to, loops: loops, rate: rate, canvasWidth: size.w, canvasHeight: size.h,
            anchorX: anchor[0], anchorY: anchor[1], pixelsPerUnit: scale, drawings: drawings
        )
    }

    /// The display frame a rig clip's own time falls in. The action player advances a clip's time in whole 1/240 s steps, the step
    /// it starts in included, so on the stage's k-th tick (1/30 s) after a clip started its time lies in (k/30, (k+1)/30]: that is
    /// frame k (and the instant it starts, time 0, frame 0). A hair either side of a frame's end (the steps' sums) counts as on it.
    public static func frame(_ seconds: Double) -> Int {
        let ending: Int = Int((seconds * Double(displayRate) - 1e-6).rounded(.up)) - 1
        return seconds >= 0 ? max(ending, 0) : ending
    }

    /// The whole number of display frames a time of the manifest stands for (`from`, `to`, a drawing's `t`: on the frames, written
    /// to six decimals, so 115/30 s reads 3.833333 s and is frame 115).
    public static func frames(_ seconds: Double) -> Int {
        Int((seconds * Double(displayRate)).rounded())
    }

    /// Whether `seconds` is a whole number of display frames (within a hundredth of a frame).
    static func onFrame(_ seconds: Double) -> Bool {
        let frames: Double = seconds * Double(displayRate)
        return abs(frames - frames.rounded()) < 0.01
    }

    static func isName(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
        return s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
    }

    /// A plain file name: letters, digits, `-`, `_`, one extension `.webp` or `.png`.
    static func isFile(_ s: String) -> Bool {
        guard s.hasSuffix(".webp") || s.hasSuffix(".png"), let first = s.unicodeScalars.first, first != "." else { return false }
        return s.unicodeScalars.allSatisfy {
            ("a"..."z").contains($0) || ("A"..."Z").contains($0) || ("0"..."9").contains($0) || $0 == "-" || $0 == "_" || $0 == "."
        } && s.split(separator: ".", omittingEmptySubsequences: false).count == 2
    }
}
