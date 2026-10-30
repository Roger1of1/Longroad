import Foundation
import Testing
@testable import FigureRig

/// The Swift action player against the JS one it ports (`createActionPlayer` in `lab/rig.js` on `claude/animation`), step for
/// step: joints within 0.01 px, and the same events, attachments, draw order and locomotion at the same steps.
@Suite("FigureActionPlayer matches the parts lab")
struct ClipGoldenTests {
    /// Joints may differ from the lab's by this much (PSD px): the libraries' last bits, and the fixture's rounding (0.001 px).
    static let pointTolerance = 0.01
    /// Angles (degrees) and the lab's other scalars.
    static let angleTolerance = 1e-3

    static func world(_ p: Vec2) -> [Double] { [p.x * RigSkeleton.unit, -p.y * RigSkeleton.unit] }
    static func distance(_ p: Vec2, _ q: [Double]) -> Double {
        let w = world(p)
        return hypot(w[0] - q[0], w[1] - q[1])
    }

    @Test("joints, events, attachments and locomotion follow the lab, step for step", arguments: 0..<5)
    func sequence(_ index: Int) throws {
        let fixture = try ClipFixture.load()
        let sequence = fixture.sequences[index]
        var replay = ClipReplay(sequence, clips: try FigureClipLibrary.loadBundled())
        var events: [ClipFixture.EventRecord] = []
        var attachments: [ClipFixture.Attachments] = []
        var locomotion: [ClipFixture.Locomotion] = []
        var samples = sequence.samples[...]
        var worstPoint = 0.0, worstAngle = 0.0, worstOther = 0.0
        for step in 1...sequence.steps {
            let fired = replay.step(to: step)
            let player = replay.player
            events += fired.map { ClipFixture.EventRecord(step: step, name: $0.name, source: $0.source, data: $0.data) }
            let now = ClipFixture.Attachments(step: step, swaps: player.attachments, order: player.arrangement)
            if attachments.last.map({ $0.swaps != now.swaps || $0.order != now.order }) ?? true { attachments.append(now) }
            let loco = ClipFixture.labName(player.locomotion)
            if locomotion.last?.loco != loco { locomotion.append(ClipFixture.Locomotion(step: step, loco: loco)) }
            guard let sample = samples.first, sample.step == step else { continue }
            samples = samples.dropFirst()
            let frame = player.current, j = frame.joints
            var points = [
                Self.distance(j.hip, sample.hip), Self.distance(j.spineMid, sample.spineMid), Self.distance(j.neck, sample.neck),
                Self.distance(j.headBase, sample.headBase), Self.distance(j.head, sample.head),
                abs(frame.channels[ChannelPose.rootX] * RigSkeleton.unit - sample.root),
            ]
            var angles = [abs(j.headAngle - sample.headAngleDeg), abs(frame.hairRotation - sample.hairRotDeg)]
            var others = [abs(frame.walkShare - sample.walkShare)]
            for side in 0...1 {
                let leg = j.legs[side], labLeg = sample.legs[side], arm = j.arms[side], labArm = sample.arms[side]
                points += [Self.distance(leg.knee, labLeg.knee), Self.distance(leg.ankle, labLeg.ankle),
                           abs(leg.miss * RigSkeleton.unit - labLeg.missPx),
                           Self.distance(arm.shoulder, labArm.shoulder), Self.distance(arm.elbow, labArm.elbow),
                           Self.distance(arm.wrist, labArm.wrist), Self.distance(arm.hand, labArm.hand)]
                angles += [abs(leg.pitch - labLeg.pitchDeg), abs(leg.toe - labLeg.toeDeg)]
                others.append(abs(arm.bow - labArm.bowUnits))
            }
            points += zip(j.tail, sample.tail).map { Self.distance($0, $1) }
            worstPoint = max(worstPoint, points.max()!)
            worstAngle = max(worstAngle, angles.max()!)
            worstOther = max(worstOther, others.max()!)
        }
        let name = sequence.name
        #expect(samples.isEmpty, "\(name): \(samples.count) samples not reached")
        #expect(worstPoint < Self.pointTolerance, "\(name): largest joint difference \(worstPoint) px")
        #expect(worstAngle < Self.angleTolerance, "\(name): largest angle difference \(worstAngle)°")
        #expect(worstOther < 1e-4, "\(name): largest difference in the walk's share or the arms' bow \(worstOther)")
        #expect(events == sequence.events, "\(name): events differ")
        if events != sequence.events {
            for (a, b) in zip(events, sequence.events) where a != b {
                Issue.record("\(name): first differing event \(a), lab \(b)")
                break
            }
        }
        #expect(attachments == sequence.attachments, "\(name): attachments differ")
        #expect(locomotion == sequence.locomotion, "\(name): locomotion differs: \(locomotion) vs \(sequence.locomotion)")
        print("CLIPGOLDEN \(name): joints \(worstPoint) px, angles \(worstAngle)°, other \(worstOther)")
    }

    @Test("the fixture covers the five clips, the stop and the start, both slopes and both stand feet")
    func coverage() throws {
        let fixture = try ClipFixture.load()
        let started = Set(fixture.sequences.flatMap { $0.events.filter { $0.name == "clipStart" }.map(\.source) })
        #expect(started == ["sit_down", "sit_idle", "stand_up", "scratch_head", "stretch"])
        let names = Set(fixture.sequences.flatMap { $0.events.map(\.name) })
        #expect(names.isSuperset(of: ["stopped", "walking", "loopStart", "clipEnd", "contact", "canInterrupt", "footPlant"]))
        #expect(Set(fixture.sequences.map(\.slopeDegrees)) == [0, 5])
        let loopStarts = fixture.sequences[0].events.filter { $0.name == "loopStart" && $0.source == "sit_idle" }
        #expect(loopStarts.count == 2)
    }
}
