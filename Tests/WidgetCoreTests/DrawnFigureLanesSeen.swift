import Foundation
import VitalsCore
@testable import WidgetCore

/// What the layers of a minute show, worked out from the table alone (docs/handoffs/living-widget.md, "The engine"), for the tests of
/// `DrawnFigureMinute`: which picture each font draws at each of a timer's seconds, which seconds a shutter shows its square at, and from
/// them every picture that can be seen at a tenth of the minute when each timer changes on time or up to a tenth late, each on its own.
/// Nothing here is the engine's own arithmetic; tools/widget-bake/minute.py does the same on the baked fonts.
struct DrawnFigureLanesSeen {
    /// A drawn picture, whatever clip shows it: the ends of an act are its postures' own pictures.
    struct Picture: Hashable, CustomStringConvertible {
        let pack: DrawnFigurePack
        let number: Int
        var description: String { "\(pack):\(number)" }
    }

    let table: DrawnFigureClips
    /// Font, then seconds value: the picture.
    private(set) var pictures: [String: [Int: Picture]] = [:]
    /// Font: the seconds values its square stands at.
    private(set) var squares: [String: Set<Int>] = [:]
    /// Seconds at which two lanes read two different pictures from one font: none.
    private(set) var clashes: [String] = []

    init(_ table: DrawnFigureClips) {
        self.table = table
        for (pack, clip) in table.clips {
            for (lane, place) in clip.lanes.enumerated() {
                let font: String = clip.fonts[place.font]
                switch clip.kind {
                case .rest:
                    for value in 0..<60 { store(Picture(pack: pack, number: 0), font, value, every: 60) }
                case .loop:
                    for window in 0..<DrawnFigureMinute.windowsALane {
                        let due: Int = lane + 20 * window
                        store(Picture(pack: pack, number: due % clip.frames), font, place.value + 2 * window, every: 60)
                        store(Picture(pack: pack, number: (due + clip.frames - 1) % clip.frames), font, place.value + 2 * window - 1, every: 60)
                    }
                case .act:
                    for window in 0..<clip.windows(lane: lane) {
                        let own: Int = lane + 1 + 20 * window
                        store(picture(pack, clip, own), font, place.value + 2 * window, every: clip.every)
                        store(picture(pack, clip, own - 1), font, place.value + 2 * window - 1, every: clip.every)
                    }
                }
            }
        }
        for (index, shutter) in table.trains.enumerated() { squares[shutter.font] = Set((0...index).map { 2 * $0 }) }
        for (index, shutter) in table.twice.enumerated() {
            squares[shutter.font] = Set((0...index).flatMap { [2 * $0, 2 * $0 + 30] })
        }
        squares[table.holds[0].font] = Set(0..<30)
        squares[table.holds[1].font] = Set(0..<15).union(30..<45)
    }

    private func picture(_ pack: DrawnFigurePack, _ clip: DrawnFigureClip, _ number: Int) -> Picture {
        if number == 0 { return Picture(pack: DrawnFigurePack(pack.age, clip.from.action), number: 0) }
        if number == clip.frames { return Picture(pack: DrawnFigurePack(pack.age, clip.to.action), number: 0) }
        return Picture(pack: pack, number: number)
    }

    private mutating func store(_ picture: Picture, _ font: String, _ value: Int, every: Int) {
        let first: Int = ((value % every) + every) % every
        for second in stride(from: first, to: 60, by: every) {
            if let other = pictures[font]?[second], other != picture { clashes.append("\(font) at \(second): \(other) and \(picture)") }
            pictures[font, default: [:]][second] = picture
        }
    }

    /// What one layer shows at each tenth of the minute when its timers are on time: its picture, and whether each shutter shows its square.
    private struct Strip {
        let picture: [Picture?]
        let masks: [[Bool]]

        init(_ layer: DrawnFigureMinute.Layer, _ seen: DrawnFigureLanesSeen) {
            /// The seconds value of a timer counting from `from` at each tenth.
            func values(_ from: Int) -> [Int] { (0..<600).map { ((($0 - from) % 600 + 600) % 600) / 10 } }
            let drawn: [Int: Picture] = seen.pictures[layer.font] ?? [:]
            switch layer.picture {
            case .timer(let from): picture = values(from).map { drawn[$0] }
            case .held(let value): picture = Array(repeating: drawn[value], count: 600)
            }
            masks = layer.masks.map { mask in
                let square: Set<Int> = seen.squares[mask.font] ?? []
                return values(mask.from).map(square.contains)
            }
        }
    }

    /// Everything wrong with what `minute` can show, a line each: a tenth at which nothing need be seen, or at which something can be seen
    /// that is neither the picture due nor the one before it. `late`: every timer may be a tenth late, each on its own. (Where a clip ends and
    /// he looks at us from there on, the clip's last picture stands a tenth longer, his head not turned yet; where he looks at us and begins a
    /// clip out of his own posture, he looks at us a tenth longer.)
    func faults(_ minute: DrawnFigureMinute, late: Bool = true) -> [String] {
        let strips: [Strip] = minute.layers.map { Strip($0, self) }
        var faults: [String] = []
        for tenth in 0..<DrawnFigureMinute.frames {
            let since: Int = DrawnFigureMinute.inMinute(tenth - minute.begins)
            // A minute that is not round is cut where it begins, its last pictures gone a late tenth after that: nobody sees it.
            if !minute.isRound, since < 2 || since == DrawnFigureMinute.frames - 1 { continue }
            let due: Picture = seen(minute, tenth)
            let before: Picture = seen(minute, tenth - 1)
            let held: Picture? = under(minute, tenth)
            let turned: [Picture] = [turnedFrom(minute, tenth), turnedAway(minute, tenth)].compactMap { $0 }
            let moments: [Int] = late ? [tenth, (tenth + 599) % 600] : [tenth]
            var sure = 0
            for strip in strips {
                guard strip.masks.allSatisfy({ mask in moments.contains { mask[$0] } }) else { continue }
                let shows: [Picture?] = moments.map { strip.picture[$0] }
                for case let picture? in shows where picture != due && !(late && picture == before) && picture != held && !turned.contains(picture) {
                    faults.append("\(tenth): \(picture) can be seen, \(due) is due")
                }
                let must: Bool = strip.masks.allSatisfy { mask in moments.allSatisfy { mask[$0] } }
                if must, shows.allSatisfy({ shown in shown.map { $0 == due || (late && $0 == before) || turned.contains($0) } ?? false }) { sure += 1 }
            }
            if sure == 0 { faults.append("\(tenth): nothing need be seen, \(due) is due") }
        }
        return faults
    }

    /// Everything wrong with what the toggle's other state shows over `minute` (`DrawnFigureLooks`), a line each: a tenth at which the piece of the
    /// backdrop can cover him and he need not be seen on it; one of a stay, but for its first two and the one after it, at which the piece need not
    /// cover him, so that two of him can be seen; and a picture of him that can be seen and is not the one due, or the one before it.
    func faults(_ looks: DrawnFigureLooks, over minute: DrawnFigureMinute, late: Bool = true) -> [String] {
        let strips: [Strip] = looks.layers.map { Strip($0, self) }
        // (A piece of the backdrop has shutters and no picture of its own: a layer that stands still.)
        let covers: [Strip] = looks.covers.map { masks in
            let any = DrawnFigurePack(looks.age, DrawnFigurePosture.stand.action)
            return Strip(DrawnFigureMinute.Layer(pack: any, font: "", picture: .held(value: 0), masks: masks), self)
        }
        func can(_ strip: Strip, _ moments: [Int]) -> Bool { strip.masks.allSatisfy { mask in moments.contains { mask[$0] } } }
        func must(_ strip: Strip, _ moments: [Int]) -> Bool { strip.masks.allSatisfy { mask in moments.allSatisfy { mask[$0] } } }
        var faults: [String] = []
        for tenth in 0..<DrawnFigureMinute.frames {
            let since: Int = DrawnFigureMinute.inMinute(tenth - minute.begins)
            if !minute.isRound, since < 2 || since == DrawnFigureMinute.frames - 1 { continue }
            let moments: [Int] = late ? [tenth, (tenth + 599) % 600] : [tenth]
            /// The stay `tenth` is one of, or one of the two tenths after it, in which the last timer may still show him.
            let near = looks.stays.first { stay in moments.contains { stay.holds($0) || stay.holds($0 - 1) } }
            let isCovered: Bool = covers.contains { can($0, moments) }
            let seen: [(picture: Picture?, isSure: Bool)] = strips.filter { can($0, moments) }.flatMap { strip in
                moments.map { (strip.picture[$0], must(strip, moments)) }
            }
            guard let near else {
                if isCovered || !seen.isEmpty { faults.append("\(tenth): the look can be seen where there is none") }
                continue
            }
            let pack = DrawnFigurePack(looks.age, near.posture.action)
            let round: Int = table.clips[pack]?.frames ?? 0
            let due: Set<Int> = Set(moments.map { round > 0 ? $0 % round : 0 })
            for (picture, _) in seen where picture?.pack != pack || !due.contains(picture?.number ?? -1) {
                faults.append("\(tenth): \(picture?.description ?? "nothing") can be seen, \(pack) \(due) is due")
            }
            if isCovered, !seen.contains(where: \.isSure) { faults.append("\(tenth): he is covered and need not be seen") }
            let passed: Int = DrawnFigureMinute.inMinute(tenth - near.begins)
            if near.frames == DrawnFigureMinute.frames || passed >= 2 && passed < near.frames, !covers.contains(where: { must($0, moments) }) {
                faults.append("\(tenth): two of him can be seen")
            }
        }
        return faults
    }

    private func seen(_ minute: DrawnFigureMinute, _ tenth: Int) -> Picture { picture(minute.due(at: tenth)) }

    /// The drawing that is due, whatever clip shows it.
    func picture(_ due: (pack: DrawnFigurePack, picture: Int)) -> Picture {
        guard let clip = table.clips[due.pack], clip.kind == .act else { return Picture(pack: due.pack, number: due.picture) }
        return picture(due.pack, clip, due.picture)
    }

    /// The picture a clip ends in where he looks at us from its end on, for that tenth and the one after it.
    private func turnedFrom(_ minute: DrawnFigureMinute, _ tenth: Int) -> Picture? {
        for now in [tenth, tenth - 1] {
            guard let stay = minute.stretch(at: now), stay.act == nil, table.isLook(stay.posture), DrawnFigureMinute.inMinute(now - stay.begins) == 0,
                  let act = minute.stretch(at: now - 1)?.act, let clip = table.clip(minute.age, act), clip.to != stay.posture
            else { continue }
            return Picture(pack: DrawnFigurePack(minute.age, clip.to.action), number: 0)
        }
        return nil
    }

    /// The picture in which he looks at us until he begins a clip out of his own posture, for the clip's first tenth and the one after it.
    private func turnedAway(_ minute: DrawnFigureMinute, _ tenth: Int) -> Picture? {
        for now in [tenth, tenth - 1] {
            guard let clip = minute.stretch(at: now), clip.act != nil, DrawnFigureMinute.inMinute(now - clip.begins) == 0,
                  let stay = minute.stretch(at: now - 1), stay.act == nil, table.look(minute.age, clip.posture) == stay.posture
            else { continue }
            return Picture(pack: DrawnFigurePack(minute.age, stay.posture.action), number: 0)
        }
        return nil
    }

    /// The held picture that stands under a clip which only changes a face.
    private func under(_ minute: DrawnFigureMinute, _ tenth: Int) -> Picture? {
        for now in [tenth, tenth - 1] {
            guard let act = minute.stretch(at: now)?.act, let clip = table.clip(minute.age, act), clip.isOver, clip.from == clip.to else { continue }
            return Picture(pack: DrawnFigurePack(minute.age, clip.from.action), number: 0)
        }
        return nil
    }
}

/// A table for the tests: clips of the lengths there are, every lane in a font of its own.
enum DrawnFigureClipsFixture {
    static let ages: [FigureAgeLevel] = [.child, .old]

    static func act(
        _ age: FigureAgeLevel, _ name: String, _ from: DrawnFigurePosture, _ to: DrawnFigurePosture, _ frames: Int, every: Int = 60,
        over: Bool = false
    ) -> (DrawnFigurePack, DrawnFigureClip) {
        let pack = DrawnFigurePack(age, DrawnFigureAction(rawValue: name))
        let count: Int = min(frames, 20)
        let clip = DrawnFigureClip(
            kind: .act, from: from, to: to, frames: frames, road: Array(repeating: 0, count: frames), widthPx: 150, heightPx: 310,
            originPx: [70, 300], fonts: (0..<count).map { "Test\(pack)\($0)" }, files: (0..<count).map { "\(pack)\($0).ttf" },
            lanes: (0..<count).map { DrawnFigureClip.Place(font: $0, value: 1) }, every: every, isOver: over
        )
        return (pack, clip)
    }

    static func loop(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture, _ frames: Int) -> (DrawnFigurePack, DrawnFigureClip) {
        let pack = DrawnFigurePack(age, posture.action)
        let clip = DrawnFigureClip(
            kind: .loop, from: posture, to: posture, frames: frames, road: Array(repeating: 100, count: frames), widthPx: 150,
            heightPx: 310, originPx: [70, 300], fonts: (0..<20).map { "Test\(pack)\($0)" }, files: (0..<20).map { "\(pack)\($0).ttf" },
            lanes: (0..<20).map { DrawnFigureClip.Place(font: $0, value: 0) }
        )
        return (pack, clip)
    }

    static func rest(_ age: FigureAgeLevel, _ posture: DrawnFigurePosture) -> (DrawnFigurePack, DrawnFigureClip) {
        let pack = DrawnFigurePack(age, posture.action)
        let clip = DrawnFigureClip(
            kind: .rest, from: posture, to: posture, frames: 0, road: [], widthPx: 100, heightPx: 310, originPx: [50, 300],
            fonts: ["Test\(pack)"], files: ["\(pack).ttf"], lanes: [DrawnFigureClip.Place(font: 0, value: 0)]
        )
        return (pack, clip)
    }

    static func shutters(_ name: String, _ count: Int) -> [DrawnFigureClips.Shutter] {
        (1...count).map { DrawnFigureClips.Shutter(font: "Test\(name)\($0)", file: "\(name)\($0).ttf") }
    }

    static func table(scenes: [DrawnFigureScene] = [], answers: [DrawnFigureAnswer] = []) -> DrawnFigureClips {
        var clips: [DrawnFigurePack: DrawnFigureClip] = [:]
        for age in ages {
            let slow: Bool = age == .old
            let drawn: [(DrawnFigurePack, DrawnFigureClip)] = [
                loop(age, .walk, slow ? 15 : 10), rest(age, .stand), rest(age, .seat), rest(age, .sleep),
                act(age, "stop", .walk, .stand, slow ? 51 : 23, every: 30), act(age, "start", .stand, .walk, slow ? 53 : 32, every: 30),
                act(age, "sit", .stand, .seat, slow ? 53 : 30), act(age, "rise", .seat, .stand, slow ? 53 : 37),
                act(age, "blink", .stand, .stand, 4, every: 6, over: true), act(age, "seatBlink", .seat, .seat, 4, every: 6, over: true),
                act(age, "doze", .seat, .sleep, 2, every: 30, over: true), act(age, "wake", .sleep, .seat, 2, every: 30, over: true),
                act(age, "stretch", .stand, .stand, 24), act(age, "waveWalk", .walk, .walk, 30),
            ]
            for (pack, clip) in drawn { clips[pack] = clip }
        }
        let holds: [DrawnFigureClips.Shutter] = [
            DrawnFigureClips.Shutter(font: "TestHold", file: "Hold.ttf"), DrawnFigureClips.Shutter(font: "TestHoldTwice", file: "HoldTwice.ttf"),
        ]
        return DrawnFigureClips(
            pxPerUnit: 0.21, scale: 3, trains: shutters("Train", 30), twice: shutters("Twice", 15), holds: holds, clips: clips,
            scenes: scenes, answers: answers,
            rests: [
                .stand: DrawnFigureRest(blink: DrawnFigureAction(rawValue: "blink"), every: 22...52),
                .seat: DrawnFigureRest(blink: DrawnFigureAction(rawValue: "seatBlink"), every: 22...52),
            ]
        )
    }
}
