import Foundation
import VitalsCore

/// A minute of his life, as one entry of the Home Screen widget's timeline plays it over and over (26 December 2026, D-UI-31;
/// docs/handoffs/living-widget.md, "The engine"): what he does in each of its 600 tenths of a second, and the layers of text that show it.
///
/// **Why a minute.** A lane is a timer's text in a font that turns the timer's seconds into a picture (or, for a shutter, into a square), and
/// only the seconds pair is read, so whatever a widget draws this way comes again after sixty seconds. Every tenth here is one of the clock's
/// minute (`tenth(at:)`): two entries that walk at the same moment show the same step.
///
/// **How it is laid.** Between `begins` and ten times sixty tenths later stand the steps: a clip, or a stay in the posture he is in. Every
/// picture that changes is drawn on relay lanes (`DrawnFigureClip`): a window two tenths long round each change, and two lanes drawing at
/// every moment. A loop goes on in the clock's step wherever he stays in it and leaves a gap where he does something else. A rest is one
/// held picture under two shutters, one tenth longer than the stay, so it still stands while the next clip's first lane begins.
///
/// **Lanes that can be one are one.** The windows of a lane are any of thirty in the minute, two seconds apart. A pair of shutters opens one
/// run of them or two (`masks`), and the same twice a minute; so a walk that pauses twice still takes twenty lanes, and a clip played again
/// exactly half a minute later no more than once.
///
/// **What it may cost** is held here and tested for every minute the widget can make: `textsAtMost` and `bytesAtMost`.
///
/// A minute that ends in another posture than it began in is cut at `begins`. Its entry has to begin after that moment and be gone before it
/// comes again (`DrawnFigureProgramme`).
public struct DrawnFigureMinute: Sendable, Equatable {
    /// The tenths of a second in a minute.
    public static let frames = 600
    /// The windows a lane can open in a minute, two seconds apart.
    public static let windowsALane = 30
    /// The most texts an entry may hold: what the phone has drawn (sequence A, November 2026: it moved, but only after a long wait).
    public static let textsAtMost = 300
    /// The most bytes the layers of an entry may take, four a pixel: his way from one posture to another, his answer to a finger. Until 30 December
    /// 2026 it was 60 MB, and Beta 2905.2 with minutes of 56 stood still on Roger's phone. In November sequence A moved there with 38 MB and a
    /// second widget beside it, 52 on one screen. (A renderer that is given too much goes on showing a picture, and nothing tells the widget so.)
    public static let bytesAtMost = 50_000_000
    /// The same for a minute he plays over and over: about sequence A alone.
    public static let roundBytesAtMost = 40_000_000
    /// The same for the minutes of a light timeline (`isLight`), which comes after one of him walking alone. Out walking that is 120 texts and 18 to
    /// 22 MB; the widget of 18 December 2026, which did move on the phone, had at most 138 and 14 MB. Seated and standing it is up to what is here.
    public static let lightTextsAtMost = 200
    public static let lightBytesAtMost = 33_000_000

    /// What he does from a tenth of the minute on.
    public struct Stretch: Sendable, Equatable {
        /// The tenth of the minute it begins at, 0 ..< 600.
        public let begins: Int
        public let frames: Int
        /// The posture he stays in, or the one the clip begins in.
        public let posture: DrawnFigurePosture
        /// The clip; nil while he stays as he is.
        public let act: DrawnFigureAction?

        public init(begins: Int, frames: Int, posture: DrawnFigurePosture, act: DrawnFigureAction? = nil) {
            self.begins = begins
            self.frames = frames
            self.posture = posture
            self.act = act
        }
    }

    /// One picture's text with its shutters.
    public struct Layer: Sendable, Equatable {
        /// What the text shows: a timer counting from so many tenths before the reference (0 or less), or a plain text of one seconds value.
        public enum Picture: Sendable, Equatable {
            case timer(from: Int)
            case held(value: Int)
        }

        /// A shutter: its font, and the tenths before the reference its timer counts from.
        public struct Mask: Sendable, Equatable {
            public let font: String
            public let from: Int

            public init(font: String, from: Int) {
                self.font = font
                self.from = from
            }
        }

        /// Whose tile it is.
        public let pack: DrawnFigurePack
        public let font: String
        public let picture: Picture
        /// Two shutters, or none for a picture held all minute long.
        public let masks: [Mask]

        public init(pack: DrawnFigurePack, font: String, picture: Picture, masks: [Mask]) {
            self.pack = pack
            self.font = font
            self.picture = picture
            self.masks = masks
        }

        public var texts: Int { 1 + masks.count }
    }

    /// Why a minute cannot be laid.
    public enum Fault: Error, Equatable {
        /// He has no such clip.
        case notDrawn(DrawnFigurePack)
        /// The clip begins in another posture than the one he is in.
        case doesNotFit(DrawnFigurePack, at: Int)
        /// The clip meets a loop in the middle of its round.
        case outOfStep(DrawnFigurePack, at: Int)
        /// The steps last this long, not a minute.
        case lasts(Int)
    }

    public let age: FigureAgeLevel
    /// The tenth of the minute its first step begins at.
    public let begins: Int
    /// What he does, in order; stays that follow each other are one.
    public let stretches: [Stretch]
    /// The layers, the lowest first: held pictures, then what moves, then what changes only a face.
    public let layers: [Layer]
    public let texts: Int
    public let bytes: Int
    /// He ends in the posture he began in: the minute can follow itself.
    public let isRound: Bool

    private let clips: [DrawnFigurePack: DrawnFigureClip]

    /// The steps of a minute that begins at the tenth `begins` with him in `posture`: `stay` takes one length here (the lower bound). A step that
    /// names the look of the posture he is in (`DrawnFigureClips.look`) turns his head to us from one tenth to the next, as the toggle he was
    /// touched on has shown it already (`DrawnFigureLooks`); one that names the posture whose look he is in turns it away again.
    public init(
        clips table: DrawnFigureClips, age: FigureAgeLevel, posture: DrawnFigurePosture, begins: Int, steps: [DrawnFigureStep]
    ) throws {
        var stretches: [Stretch] = []
        var used: [DrawnFigurePack: DrawnFigureClip] = [:]
        var now: DrawnFigurePosture = posture
        var passed = 0

        func clip(_ action: DrawnFigureAction) throws -> DrawnFigureClip {
            let pack = DrawnFigurePack(age, action)
            guard let clip = table.clips[pack] else { throw Fault.notDrawn(pack) }
            used[pack] = clip
            return clip
        }
        /// A loop is entered and left at the beginning of its round.
        func inStep(_ posture: DrawnFigurePosture, at tenth: Int) throws -> Bool {
            let held: DrawnFigureClip = try clip(posture.action)
            return held.kind != .loop || tenth % held.frames == 0
        }

        for step in steps {
            let tenth: Int = Self.inMinute(begins + passed)
            switch step {
            case .stay(let tenths):
                _ = try clip(now.action)
                let length: Int = tenths.lowerBound
                if let last = stretches.last, last.act == nil, last.posture == now {
                    stretches[stretches.count - 1] = Stretch(begins: last.begins, frames: last.frames + length, posture: now)
                } else {
                    stretches.append(Stretch(begins: tenth, frames: length, posture: now))
                }
                passed += length
            case .act(let action):
                let pack = DrawnFigurePack(age, action)
                let act: DrawnFigureClip = try clip(action)
                if act.kind != .act, let look = table.look(age, now), look == act.from {
                    now = look
                    continue
                }
                if act.kind != .act, table.look(age, act.from) == now {
                    now = act.from
                    continue
                }
                guard act.kind == .act, act.from == now else { throw Fault.doesNotFit(pack, at: tenth) }
                guard try inStep(act.from, at: tenth), try inStep(act.to, at: Self.inMinute(tenth + act.frames)) else {
                    throw Fault.outOfStep(pack, at: tenth)
                }
                stretches.append(Stretch(begins: tenth, frames: act.frames, posture: now, act: action))
                passed += act.frames
                now = act.to
            }
        }
        guard passed == Self.frames else { throw Fault.lasts(passed) }
        // (Where his head turns to us as the minute begins, it begins in the look.)
        let isRound: Bool = now == (stretches.first?.posture ?? posture)
        self.age = age
        self.begins = Self.inMinute(begins)
        self.stretches = stretches
        self.isRound = isRound
        self.clips = used
        let layers: [Layer] = Self.layers(of: stretches, isRound: isRound, clips: used, age: age, table: table)
        self.layers = layers
        self.texts = layers.reduce(0) { $0 + $1.texts }
        self.bytes = layers.reduce(0) { sum, layer in sum + layer.texts * (used[layer.pack]?.layerBytes ?? 0) }
    }

    /// The same minute with other layers: for the tests, which take a lane away and expect to see it.
    init(_ minute: DrawnFigureMinute, layers: [Layer]) {
        self.age = minute.age
        self.begins = minute.begins
        self.stretches = minute.stretches
        self.isRound = minute.isRound
        self.clips = minute.clips
        self.layers = layers
        self.texts = layers.reduce(0) { $0 + $1.texts }
        self.bytes = layers.reduce(0) { sum, layer in sum + layer.texts * (minute.clips[layer.pack]?.layerBytes ?? 0) }
    }

    /// Whether the phone can be asked to draw it.
    public var isWithinBudget: Bool { texts <= Self.textsAtMost && bytes <= Self.bytesAtMost }

    /// Whether the phone can be asked to draw it over and over.
    public var isWithinRoundBudget: Bool { texts <= Self.textsAtMost && bytes <= Self.roundBytesAtMost }

    /// Whether it may be the last thing on the screen for as long as the system does not come: it can follow itself, and is light enough to.
    var mayStay: Bool { isRound && isWithinRoundBudget }

    /// Whether it asks little enough of the phone to begin with.
    public var isLight: Bool { texts <= Self.lightTextsAtMost && bytes <= Self.lightBytesAtMost }

    /// What he is in the middle of at `date`, for the tester's line: a clip, or the posture he stays in.
    public func doing(at date: Date) -> DrawnFigureAction? {
        stretch(at: Self.tenth(at: date)).map { $0.act ?? $0.posture.action }
    }

    /// What he does from the tenth `from`, at which a clip or a stay is under way or begins, until `to`: the steps a minute like it is laid from.
    func steps(from: Int, to: Int) -> [DrawnFigureStep] {
        var steps: [DrawnFigureStep] = []
        var at: Int = from
        var posture: DrawnFigurePosture?
        while at < to, let stretch = stretch(at: at) {
            // His head has turned to us from one tenth to the next.
            if let posture, posture != stretch.posture { steps.append(.act(stretch.posture.action)) }
            let left: Int = stretch.frames - Self.inMinute(at - stretch.begins)
            if let act = stretch.act {
                steps.append(.act(act))
                at += left
                posture = clips[DrawnFigurePack(age, act)]?.to
            } else {
                let length: Int = min(left, to - at)
                steps.append(.stay(length...length))
                at += length
                posture = stretch.posture
            }
        }
        return steps
    }

    /// How high he comes over the ground in any posture he is in during this minute, column by column the highest. A finger may find him in each of
    /// them, and what it shows over him is laid once for the whole entry (`SceneTouchPlace`): so it lies on him in none.
    public var tops: DrawnFigureClip.Tops {
        let postures: Set<DrawnFigurePosture> = Set(stretches.map(\.posture))
        let all: [DrawnFigureClip.Tops] = postures.compactMap { clips[DrawnFigurePack(age, $0.action)]?.tops }
        return .highest(all)
    }

    /// The plain text whose last glyph is the picture a font draws at `value`, as a timer's text would be at that second.
    public static func text(at value: Int) -> String {
        "0:" + (value < 10 ? "0" : "") + String(value)
    }

    /// One font of every clip it plays, and one shutter: what the widget asks CoreText about before it draws a timer, since a font that is
    /// not registered would show the timer's digits.
    public var sampledFonts: [String] {
        let shutter: String? = layers.lazy.compactMap(\.masks.first?.font).first
        let packs: [DrawnFigurePack] = Set(layers.map(\.pack)).sorted()
        return packs.compactMap { clips[$0]?.fonts.first } + [shutter].compactMap { $0 }
    }

    /// The clip a layer's tile is of.
    public func clip(_ layer: Layer) -> DrawnFigureClip? { clips[layer.pack] }

    /// The clip `action` as this minute plays it.
    public func clip(_ action: DrawnFigureAction) -> DrawnFigureClip? { clips[DrawnFigurePack(age, action)] }

    // MARK: The clock

    /// A tenth of the minute, 0 ..< 600.
    static func inMinute(_ tenth: Int) -> Int { ((tenth % frames) + frames) % frames }

    /// The tenths of a second since 1970 that have passed at `date` (a date meant to fall on a tenth may lie a hair before it).
    public static func tenths(at date: Date) -> Int { Int((date.timeIntervalSince1970 * 10 + 0.001).rounded(.down)) }

    public static func date(tenths: Int) -> Date { Date(timeIntervalSince1970: Double(tenths) / 10) }

    /// The tenth of the clock's minute at `date`.
    public static func tenth(at date: Date) -> Int { inMinute(tenths(at: date)) }

    /// The date the timers of an entry made at `date` count from: the start of its UTC day less a minute, so that every timer's date is past
    /// (none counts down), all lanes are in step, and every entry and timeline of one day draws the very same timers (Roger, TestFlight 1970.2:
    /// "有时候打开widget会闪烁": WidgetKit may animate a timer that is given a new date).
    public static func reference(for date: Date) -> Date {
        let day: Double = (date.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400
        return Date(timeIntervalSince1970: day - 60)
    }

    // MARK: What is due

    /// The picture due during the tenth `tenth` of the minute: which of a clip's pictures 0 ... N.
    public func due(at tenth: Int) -> (pack: DrawnFigurePack, picture: Int) {
        let now: Int = Self.inMinute(tenth)
        guard let stretch = stretch(at: now) else { return (DrawnFigurePack(age, DrawnFigurePosture.stand.action), 0) }
        if let act = stretch.act { return (DrawnFigurePack(age, act), Self.inMinute(now - stretch.begins)) }
        let pack = DrawnFigurePack(age, stretch.posture.action)
        let round: Int = clips[pack]?.frames ?? 0
        return (pack, round > 0 ? now % round : 0)
    }

    /// The stretch he is in during the tenth `tenth`.
    public func stretch(at tenth: Int) -> Stretch? {
        stretches.first { Self.inMinute(tenth - $0.begins) < $0.frames }
    }

    /// One picture as a text that stands still.
    public struct Still: Sendable, Equatable {
        public let pack: DrawnFigurePack
        public let font: String
        /// The seconds value the font draws it for.
        public let value: Int
        /// How often it is laid on itself: twice where the clip's own lanes draw every picture twice, so that its soft edges are the same and
        /// nothing changes when he begins to move.
        public let copies: Int
    }

    /// The picture due during `tenth` (a cold start's first moment).
    public func still(at tenth: Int) -> Still? {
        let (pack, picture): (DrawnFigurePack, Int) = due(at: tenth)
        guard let clip = clips[pack] else { return nil }
        let place: DrawnFigureClip.Place
        let value: Int
        switch clip.kind {
        case .rest:
            place = clip.lanes[0]
            value = place.value
        case .loop:
            let now: Int = Self.inMinute(tenth)
            place = clip.lanes[now % DrawnFigureClip.lanesAtMost]
            value = place.value + 2 * (now / DrawnFigureClip.lanesAtMost)
        case .act:
            let change: Int = max(picture - 1, 0)
            place = clip.lanes[change % DrawnFigureClip.lanesAtMost]
            // Picture 0 stands in lane 0 at the value before its first own picture.
            value = picture == 0 ? place.value - 1 : place.value + 2 * (change / DrawnFigureClip.lanesAtMost)
        }
        return Self.still(pack, clip, font: place.font, value: value)
    }

    /// The picture he stands in where he may not move (Reduce Motion, Always-On, switched off): the first one of the posture he is in during
    /// `tenth`, so never one in the middle of a gesture or with his eyes just closed.
    public func posed(at tenth: Int) -> Still? {
        guard let posture = stretch(at: tenth)?.posture ?? stretches.first?.posture else { return nil }
        let pack = DrawnFigurePack(age, posture.action)
        guard let clip = clips[pack], let place = clip.lanes.first else { return nil }
        return Self.still(pack, clip, font: place.font, value: place.value)
    }

    private static func still(_ pack: DrawnFigurePack, _ clip: DrawnFigureClip, font: Int, value: Int) -> Still {
        Still(pack: pack, font: clip.fonts[font], value: ((value % 60) + 60) % 60, copies: clip.kind == .rest ? 1 : 2)
    }

    // MARK: The layers

    /// The changes a lane draws: their font and timer, the first window's place in the two seconds, and which of the minute's thirty windows
    /// are open.
    private struct Lane {
        struct Key: Hashable {
            let pack: DrawnFigurePack
            let font: Int
            /// The picture timer's offset, up to what the font repeats after.
            let phase: Int
            /// The tenth of every two seconds at which the picture changes.
            let turns: Int
        }

        let from: Int
        var open: [Bool]
    }

    static func layers(
        of stretches: [Stretch], isRound: Bool, clips: [DrawnFigurePack: DrawnFigureClip], age: FigureAgeLevel, table: DrawnFigureClips
    ) -> [Layer] {
        var lanes: [Lane.Key: Lane] = [:]
        var order: [Lane.Key] = []

        /// The change of picture in the middle of the window round `tenth`, read at `place` in the window of its lane that comes `later` windows
        /// after the lane's first.
        func open(_ pack: DrawnFigurePack, _ clip: DrawnFigureClip, _ place: DrawnFigureClip.Place, at tenth: Int, later: Int) {
            let from: Int = tenth - 20 * later - 10 * place.value
            let repeats: Int = 10 * clip.every
            let phase: Int = ((from % repeats) + repeats) % repeats
            let now: Int = inMinute(tenth)
            let key = Lane.Key(pack: pack, font: place.font, phase: phase, turns: now % 20)
            if lanes[key] == nil {
                lanes[key] = Lane(from: from, open: Array(repeating: false, count: windowsALane))
                order.append(key)
            }
            lanes[key]?.open[now / 20] = true
        }

        for stretch in stretches {
            let pack = DrawnFigurePack(age, stretch.act ?? stretch.posture.action)
            guard let clip = clips[pack], clip.kind != .rest else { continue }
            for step in 1...max(stretch.frames, 1) {
                let tenth: Int = inMinute(stretch.begins + step)
                if clip.kind == .loop {
                    // The clock's step: lane i has the tenths i + 20 k.
                    let lane: Int = tenth % DrawnFigureClip.lanesAtMost
                    open(pack, clip, clip.lanes[lane], at: tenth, later: tenth / DrawnFigureClip.lanesAtMost)
                } else {
                    let lane: Int = (step - 1) % DrawnFigureClip.lanesAtMost
                    open(pack, clip, clip.lanes[lane], at: stretch.begins + step, later: (step - 1) / DrawnFigureClip.lanesAtMost)
                }
            }
        }

        var moving: [Layer] = []
        var faces: [Layer] = []
        for key in order {
            guard let lane = lanes[key], let clip = clips[key.pack] else { continue }
            for masks in Self.masks(open: lane.open, turns: key.turns, table: table) {
                let layer = Layer(pack: key.pack, font: clip.fonts[key.font], picture: .timer(from: past(lane.from)), masks: masks)
                if clip.isOver, clip.from == clip.to { faces.append(layer) } else { moving.append(layer) }
            }
        }
        return held(stretches, isRound: isRound, clips: clips, age: age, table: table) + moving + faces
    }

    /// A timer's date is never ahead of the reference: a timer that counts down would show another number.
    private static func past(_ from: Int) -> Int { inMinute(from) - frames }

    /// The pairs of shutters that open exactly the windows `open` of a lane whose picture changes at the tenth `turns` of every two seconds:
    /// one pair for up to two runs of windows, or for up to two that come again half a minute later; more pairs beyond that.
    ///
    /// The first shutter's squares begin with the windows and last a second, the second's end with them, so where both show one the window is
    /// open. One run: both shutters take the train of its length. Two: the first shutter runs from the first run's beginning to the second
    /// one's end, the second from the second one's beginning round to the first one's end, and both are there only in the two runs.
    private static func masks(open: [Bool], turns: Int, table: DrawnFigureClips) -> [[Layer.Mask]] {
        let half: Int = windowsALane / 2
        let isTwice: Bool = (0..<half).allSatisfy { open[$0] == open[$0 + half] }
        let ring: Int = isTwice && runs(open).count > 2 ? half : windowsALane
        let fonts: [DrawnFigureClips.Shutter] = ring == half ? table.twice : table.trains
        let found: [(first: Int, count: Int)] = runs(Array(open.prefix(ring)))

        func pair(opens: Int, last: Int, closes: Int, end: Int) -> [Layer.Mask] {
            let ahead: Int = (((last - opens) % ring) + ring) % ring
            let after: Int = (((end - closes) % ring) + ring) % ring
            return [
                Layer.Mask(font: fonts[ahead].font, from: past(turns + 20 * opens - 1)),
                Layer.Mask(font: fonts[after].font, from: past(turns + 20 * closes - 9)),
            ]
        }
        var pairs: [[Layer.Mask]] = []
        for index in stride(from: 0, to: found.count, by: 2) {
            let one: (first: Int, count: Int) = found[index]
            let two: (first: Int, count: Int) = index + 1 < found.count ? found[index + 1] : one
            let oneEnds: Int = one.first + one.count - 1
            let twoEnds: Int = two.first + two.count - 1
            pairs.append(pair(opens: one.first, last: twoEnds, closes: two.first, end: oneEnds))
        }
        return pairs
    }

    /// The runs of open windows in a ring of them; a ring that is open all round is one run.
    static func runs(_ open: [Bool]) -> [(first: Int, count: Int)] {
        let ring: Int = open.count
        if open.allSatisfy({ $0 }) { return ring > 0 ? [(0, ring)] : [] }
        var found: [(first: Int, count: Int)] = []
        for first in 0..<ring where open[first] && !open[(first + ring - 1) % ring] {
            var count = 0
            while open[(first + count) % ring] { count += 1 }
            found.append((first, count))
        }
        return found
    }

    /// The held pictures: a rest from the moment he comes to it until a tenth after he leaves it, through every blink. A shutter of a held
    /// picture shows its square for half a minute, so a longer rest is two pieces that overlap by a tenth; two rests of one picture that are
    /// alike and half a minute apart are one lane; a rest of a whole minute needs no shutter at all (`standing`).
    private static func held(
        _ stretches: [Stretch], isRound: Bool, clips: [DrawnFigurePack: DrawnFigureClip], age: FigureAgeLevel, table: DrawnFigureClips
    ) -> [Layer] {
        var rests: [(posture: DrawnFigurePosture, begins: Int, frames: Int)] = []
        for stretch in stretches {
            var isHeld: Bool = clips[DrawnFigurePack(age, stretch.posture.action)]?.kind == .rest
            if let act = stretch.act {
                let clip: DrawnFigureClip? = clips[DrawnFigurePack(age, act)]
                isHeld = isHeld && clip?.isOver == true && clip?.from == clip?.to
            }
            guard isHeld else { continue }
            if let last = rests.last, last.posture == stretch.posture, inMinute(last.begins + last.frames - stretch.begins) == 0 {
                rests[rests.count - 1].frames += stretch.frames
            } else {
                rests.append((stretch.posture, stretch.begins, stretch.frames))
            }
        }
        // The rest the minute ends in goes on where the minute begins again.
        if isRound, rests.count > 1, let first = rests.first, let last = rests.last, first.posture == last.posture,
           inMinute(last.begins + last.frames - first.begins) == 0 {
            rests[0] = (first.posture, last.begins, last.frames + first.frames)
            rests.removeLast()
        }

        return standing(rests.map { ($0.posture, $0.begins, $0.frames + 1) }, table: table).compactMap { piece in
            let pack = DrawnFigurePack(age, piece.posture.action)
            guard let clip = clips[pack], let place = clip.lanes.first else { return nil }
            return Layer(pack: pack, font: clip.fonts[place.font], picture: .held(value: place.value), masks: piece.masks)
        }
    }

    /// The shutters under which something stands still in each of `windows`, `frames` tenths from `begins` on; what it is, `posture` says. None
    /// for a window of a whole minute.
    static func standing(
        _ windows: [(posture: DrawnFigurePosture, begins: Int, frames: Int)], table: DrawnFigureClips
    ) -> [(posture: DrawnFigurePosture, masks: [Layer.Mask])] {
        var found: [(posture: DrawnFigurePosture, masks: [Layer.Mask])] = []
        var pieces: [(posture: DrawnFigurePosture, begins: Int, frames: Int)] = []
        let longest: Int = frames / 2
        for window in windows {
            guard window.frames < frames else {
                pieces.append((window.posture, window.begins, frames))
                continue
            }
            var begins: Int = window.begins
            var left: Int = window.frames
            while left > 0 {
                let piece: Int = min(left, longest)
                pieces.append((window.posture, begins, piece))
                begins += piece - 1
                left -= piece == left ? piece : piece - 1
            }
        }
        while let piece = pieces.first {
            pieces.removeFirst()
            let again: Int? = pieces.firstIndex { other in
                other.posture == piece.posture && other.frames == piece.frames && inMinute(other.begins - piece.begins) == longest
            }
            var masks: [Layer.Mask] = []
            if let again, piece.frames <= longest / 2 {
                pieces.remove(at: again)
                let font: String = table.holds[1].font
                masks = [
                    Layer.Mask(font: font, from: past(piece.begins)),
                    Layer.Mask(font: font, from: past(piece.begins + piece.frames - longest / 2)),
                ]
            } else if piece.frames < frames {
                let font: String = table.holds[0].font
                masks = [
                    Layer.Mask(font: font, from: past(piece.begins)),
                    Layer.Mask(font: font, from: past(piece.begins + piece.frames - longest)),
                ]
            }
            found.append((piece.posture, masks))
        }
        return found
    }
}
