import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// A minute of his life on its lanes (26 December 2026, D-UI-31; docs/handoffs/living-widget.md, "The engine"): at every tenth of it, at
/// every join, pause and hold, with every timer on time or up to 100 ms late, each on its own, something is seen, and never a picture but
/// the one due or the one before it (`DrawnFigureLanesSeen`); what a minute costs; and what cannot be laid is refused.
@Suite("The living widget: a minute on its lanes")
struct DrawnFigureMinuteTests {

    private static let table: DrawnFigureClips = DrawnFigureClipsFixture.table()
    private static let seen = DrawnFigureLanesSeen(table)

    private static func act(_ name: String) -> DrawnFigureStep { .act(DrawnFigureAction(rawValue: name)) }
    private static func stay(_ tenths: Int) -> DrawnFigureStep { .stay(tenths...tenths) }

    private func minute(
        _ age: FigureAgeLevel = .child, _ posture: DrawnFigurePosture = .walk, at begins: Int = 0, steps: [DrawnFigureStep]
    ) throws -> DrawnFigureMinute {
        try DrawnFigureMinute(clips: Self.table, age: age, posture: posture, begins: begins, steps: steps)
    }

    /// No fault, late or on time.
    private func expectSound(_ minute: DrawnFigureMinute, _ what: String) {
        #expect(Self.seen.faults(minute, late: false) == [], "\(what), on time")
        #expect(Self.seen.faults(minute) == [], "\(what), each timer late or not")
    }

    @Test("a walk, a stand, a seat and a sleep that last all minute: sixty texts for the walk, one text without a shutter for a rest")
    func whole() throws {
        let walk = try minute(steps: [Self.stay(600)])
        #expect(walk.texts == 60 && walk.bytes == 60 * 150 * 310 * 4 && walk.isRound && walk.isWithinBudget)
        expectSound(walk, "walk")
        for posture in [DrawnFigurePosture.stand, .seat, .sleep] {
            let rest = try minute(.child, posture, at: 123, steps: [Self.stay(600)])
            #expect(rest.texts == 1 && rest.layers.count == 1 && rest.layers[0].masks.isEmpty)
            expectSound(rest, "\(posture)")
        }
    }

    @Test("he stops, stands and goes on, once and twice a minute: the walk's lanes pause, and a scene half a minute after its like costs nothing more but its own blink")
    func pauses() throws {
        let look: [DrawnFigureStep] = [Self.act("stop"), Self.stay(35), Self.act("start")]
        let once = try minute(at: 100, steps: look + [Self.stay(510)])
        #expect(once.texts == 60 + 60 + 60 + 3)
        expectSound(once, "one look")
        let twice = try minute(at: 100, steps: look + [Self.stay(210)] + look + [Self.stay(210)])
        #expect(twice.texts == once.texts)
        expectSound(twice, "two looks")
        // The older man, whose step is a second and a half and whose stop is longer than a font's half minute of lanes.
        let old: [DrawnFigureStep] = [Self.act("stop"), Self.stay(46), Self.act("start")]
        let slow = try minute(.old, at: 105, steps: old + [Self.stay(150)] + old + [Self.stay(150)])
        #expect(slow.texts == 60 + 60 + 60 + 3)
        expectSound(slow, "two looks of the older man")
    }

    @Test("a stretch on the way, a wave without a stop, and both in one minute stay under what the phone has drawn")
    func scenes() throws {
        let stretch: [DrawnFigureStep] = [
            Self.act("stop"), Self.stay(12), Self.act("blink"), Self.stay(4), Self.act("stretch"), Self.stay(8), Self.act("blink"), Self.stay(9),
            Self.act("start"),
        ]
        let frames: Int = 23 + 12 + 4 + 4 + 24 + 8 + 4 + 9 + 32
        let one = try minute(at: 40, steps: stretch + [Self.stay(600 - frames)])
        #expect(one.texts <= DrawnFigureMinute.textsAtMost && one.isWithinBudget)
        expectSound(one, "a stretch")
        let wave = try minute(.old, at: 30, steps: [Self.act("waveWalk"), Self.stay(570)])
        #expect(wave.texts == 120)
        expectSound(wave, "a wave")
    }

    @Test("he sits down and stays, gets up and goes on, falls asleep and wakes: the minute that is not round is sound everywhere but where it is cut")
    func changes() throws {
        for age in DrawnFigureClipsFixture.ages {
            let slow: Bool = age == .old
            let down: Int = slow ? 51 + 6 + 53 : 23 + 6 + 30
            let sits = try minute(age, at: 30, steps: [Self.stay(60), Self.act("stop"), Self.stay(6), Self.act("sit"), Self.stay(600 - 60 - down)])
            #expect(!sits.isRound)
            expectSound(sits, "\(age) sits down")
            // Up and off again, on the beginning of a step.
            let rises = try minute(
                age, .seat, steps: [
                    Self.stay(slow ? 109 : 121), Self.act("rise"), Self.stay(10), Self.act("start"), Self.stay(slow ? 375 : 400),
                ]
            )
            expectSound(rises, "\(age) gets up")
            let sleeps = try minute(age, .seat, at: 7, steps: [Self.stay(70), Self.act("doze"), Self.stay(528)])
            expectSound(sleeps, "\(age) falls asleep")
            #expect(sleeps.texts <= 30)
        }
    }

    @Test("blinks lie over the held rest: four a minute take the lanes of one where they fall two by two, and the rest is not cut")
    func blinks() throws {
        // At 30, 210 (three rounds of the blink's font on) and half a minute later each.
        let half: [DrawnFigureStep] = [Self.act("seatBlink"), Self.stay(176), Self.act("seatBlink"), Self.stay(116)]
        let four = try minute(.child, .seat, at: 30, steps: half + half)
        #expect(four.texts == 1 + 12, "\(four.texts)")
        #expect(four.layers.first?.masks.isEmpty == true, "the rest lies at the bottom, all minute long")
        expectSound(four, "four blinks")
        let odd = try minute(.child, .stand, at: 0, steps: [Self.stay(31), Self.act("blink"), Self.stay(44), Self.act("blink"), Self.stay(517)])
        #expect(odd.texts == 1 + 24)
        expectSound(odd, "two blinks")
    }

    @Test("a held picture of any length, once or twice a minute, anywhere in the minute")
    func holds() throws {
        for length in [1, 149, 150, 299, 300, 500] {
            for begins in [0, 333, 599] {
                let frames: Int = 30 + 37 + length
                let one = try minute(.child, .seat, at: begins, steps: [Self.act("rise"), Self.stay(length), Self.act("sit"), Self.stay(600 - frames)])
                #expect(Self.seen.faults(one) == [], "a stand of \(length) from \(begins)")
                guard 2 * frames < 560 else { continue }
                let step: [DrawnFigureStep] = [Self.act("rise"), Self.stay(length), Self.act("sit"), Self.stay(300 - frames)]
                let two = try minute(.child, .seat, at: begins, steps: step + step)
                #expect(Self.seen.faults(two) == [], "two stands of \(length) from \(begins)")
            }
        }
    }

    @Test("whatever he does: a hundred minutes put together at random from what fits")
    func anything() throws {
        var dice = SplitMix(seed: 20_261_226)
        var laid = 0
        while laid < 100 {
            let age: FigureAgeLevel = dice.next(2) == 0 ? .child : .old
            let round: Int = age == .old ? 15 : 10
            let begins: Int = round * dice.next(600 / round)
            var steps: [DrawnFigureStep] = []
            var posture = DrawnFigurePosture.walk
            var passed = 0
            // Something, a stay, something ..., until less than eight seconds are left.
            while passed < 520 {
                let acts: [(DrawnFigurePack, DrawnFigureClip)] = Self.table.clips.filter { $0.key.age == age && $0.value.kind == .act && $0.value.from == posture }
                    .sorted { $0.key < $1.key }
                let (pack, clip): (DrawnFigurePack, DrawnFigureClip) = acts[dice.next(acts.count)]
                var stays: Int = posture == .walk ? round * dice.next(7) : 1 + dice.next(90)
                // An act that ends in the walk ends on the beginning of a step.
                if clip.to == .walk, posture != .walk {
                    stays += (round - (begins + passed + stays + clip.frames) % round) % round
                }
                guard passed + stays + clip.frames <= 600 else { break }
                if stays > 0 { steps.append(Self.stay(stays)) }
                steps.append(.act(pack.action))
                passed += stays + clip.frames
                posture = clip.to
            }
            guard passed < 600 else { continue }
            steps.append(Self.stay(600 - passed))
            let made = try minute(age, at: begins, steps: steps)
            let faults: [String] = Self.seen.faults(made)
            #expect(faults == [], "\(age) from \(begins): \(steps)")
            guard faults.isEmpty else { return }
            laid += 1
        }
    }

    @Test("the picture due as a text that stands still is the picture its font draws at that value")
    func still() throws {
        let made = try minute(at: 100, steps: [Self.act("stop"), Self.stay(12), Self.act("blink"), Self.stay(19), Self.act("start"), Self.stay(510)])
        for tenth in 0..<600 {
            let still = try #require(made.still(at: tenth))
            let (pack, picture): (DrawnFigurePack, Int) = made.due(at: tenth)
            let drawn = try #require(Self.seen.pictures[still.font]?[still.value], "\(tenth)")
            let clip = try #require(Self.table.clips[pack])
            // The ends of an act are named after its postures.
            let isEnd: Bool = clip.kind == .act && picture == 0
            #expect(drawn.number == (isEnd ? 0 : picture) && (isEnd || drawn.pack == pack), "\(tenth): \(drawn) for \(pack) \(picture)")
            #expect(still.copies == (clip.kind == .rest ? 1 : 2), "as often as his lanes draw it")
        }
    }

    @Test("where he may not move he stands in his posture's first picture, never in the middle of a gesture; and every tile fits the one box of his age")
    func posed() throws {
        let made = try minute(at: 100, steps: [Self.act("stop"), Self.stay(12), Self.act("blink"), Self.stay(19), Self.act("start"), Self.stay(510)])
        for tenth in 0..<600 {
            let still = try #require(made.posed(at: tenth))
            let drawn = try #require(Self.seen.pictures[still.font]?[still.value], "\(tenth)")
            let posture = try #require(made.stretch(at: tenth)?.posture)
            #expect(drawn.number == 0 && still.pack.action == posture.action, "\(tenth): \(drawn)")
        }
        for age in Set(Self.table.clips.keys.map(\.age)) {
            let box = try #require(Self.table.box(age))
            for (pack, clip) in Self.table.clips where pack.age == age {
                let place: (x: Int, y: Int) = box.place(of: clip)
                #expect(place.x >= 0 && place.y >= 0 && place.x + clip.widthPx <= box.widthPx && place.y + clip.heightPx <= box.heightPx, "\(pack)")
            }
        }
        #expect(made.sampledFonts.count == 6, "of each of the five clips one, and a shutter: \(made.sampledFonts)")
        #expect(made.doing(at: DrawnFigureMinute.date(tenths: made.begins)) == DrawnFigureAction(rawValue: "stop"))
        let walks = try #require(Self.table.held(made.age, .walk)?.tops)
        let stands = try #require(Self.table.held(made.age, .stand)?.tops)
        #expect(made.tops == .highest([stands, walks]), "a touch finds him walking, or standing for some seconds")
        #expect(DrawnFigureMinute.text(at: 7) == "0:07" && DrawnFigureMinute.text(at: 42) == "0:42")
    }

    @Test("the clock: a tenth of the minute is the same for every date in step with it")
    func clock() {
        let date = Date(timeIntervalSince1970: 1_798_300_800 + 754.3)
        #expect(DrawnFigureMinute.tenth(at: date) == 343)
        #expect(DrawnFigureMinute.date(tenths: DrawnFigureMinute.tenths(at: date)) == date)
        let day: Date = DrawnFigureMinute.reference(for: date)
        #expect(DrawnFigureMinute.tenth(at: day) == 0, "every timer counts from a whole minute")
    }

    @Test("what does not fit is refused: a clip he has not, one that begins elsewhere, one out of step with the walk, and steps that are no minute")
    func refused() {
        let child: FigureAgeLevel = .child
        #expect(throws: DrawnFigureMinute.Fault.notDrawn(DrawnFigurePack(child, DrawnFigureAction(rawValue: "dance")))) {
            try minute(steps: [Self.act("dance"), Self.stay(500)])
        }
        #expect(throws: DrawnFigureMinute.Fault.doesNotFit(DrawnFigurePack(child, DrawnFigureAction(rawValue: "start")), at: 0)) {
            try minute(steps: [Self.act("start"), Self.stay(568)])
        }
        #expect(throws: DrawnFigureMinute.Fault.outOfStep(DrawnFigurePack(child, DrawnFigureAction(rawValue: "stop")), at: 5)) {
            try minute(at: 0, steps: [Self.stay(5), Self.act("stop"), Self.stay(572)])
        }
        #expect(throws: DrawnFigureMinute.Fault.outOfStep(DrawnFigurePack(child, DrawnFigureAction(rawValue: "start")), at: 53)) {
            try minute(at: 0, steps: [Self.act("stop"), Self.stay(30), Self.act("start"), Self.stay(515)])
        }
        #expect(throws: DrawnFigureMinute.Fault.lasts(599)) { try minute(steps: [Self.stay(599)]) }
        #expect(throws: DrawnFigureMinute.Fault.notDrawn(DrawnFigurePack(child, DrawnFigureAction(rawValue: "run")))) { try minute(.child, .run, steps: [Self.stay(600)]) }
    }

    @Test("the check itself: a lane that is taken away, and a shutter a tenth off, are found")
    func theCheckSeesFaults() throws {
        let walk = try minute(steps: [Self.stay(600)])
        #expect(Self.seen.faults(Self.changed(walk) { $0.removeFirst() }).isEmpty == false)
        let shifted: DrawnFigureMinute = Self.changed(walk) { layers in
            let layer: DrawnFigureMinute.Layer = layers[3]
            let masks: [DrawnFigureMinute.Layer.Mask] = layer.masks.map { DrawnFigureMinute.Layer.Mask(font: $0.font, from: $0.from - 10) }
            layers[3] = DrawnFigureMinute.Layer(pack: layer.pack, font: layer.font, picture: layer.picture, masks: masks)
        }
        #expect(Self.seen.faults(shifted, late: false).isEmpty == false)
        #expect(Self.seen.clashes == [])
    }

    private static func changed(_ minute: DrawnFigureMinute, _ change: (inout [DrawnFigureMinute.Layer]) -> Void) -> DrawnFigureMinute {
        var layers: [DrawnFigureMinute.Layer] = minute.layers
        change(&layers)
        return DrawnFigureMinute(minute, layers: layers)
    }
}

/// Numbers that look thrown and are the same on every machine.
struct SplitMix {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// 0 ..< `count`.
    mutating func next(_ count: Int) -> Int {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed: UInt64 = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        mixed ^= mixed >> 31
        return Int(mixed % UInt64(count))
    }
}
