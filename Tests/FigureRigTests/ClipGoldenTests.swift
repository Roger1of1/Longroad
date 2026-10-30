import Foundation
import Testing
@testable import FigureRig

/// The Swift action player against the JS one it ports (`createActionPlayer` in `lab/rig.js`, the clips in `clips/`): the
/// same calls frame for frame, the same events, swaps, draw order and locomotion at every frame, and the final joints within
/// 0.01 px at the sampled frames. The fixture is `tools/figure-rig/fixtures/lab-clip-frames.json`
/// (`tools/figure-rig/export_lab_clips.js`).
@Suite("FigureActionPlayer matches the parts lab")
struct ClipGoldenTests {
    /// Joint positions (PSD px) and the lab's scalars (degrees, radians, lab units) may differ by this much. Both run the same
    /// formulas in doubles; what remains is the libraries' last bits through 240 steps a second, and the fixture's rounding
    /// (1e-8 units).
    static let pointTolerance = 0.01
    static let scalarTolerance = 1e-4
    static let meshTolerance = 0.01

    static let fixture = Result { try ClipFixture.load() }

    /// The largest point (px) and scalar differences between a Swift skeleton (lab space) and the lab's.
    static func differences(_ j: LabJoints, hairRotation: Double, _ lab: ClipFixture.Joints) -> (points: Double, scalars: Double) {
        let u = RigSkeleton.unit
        func d(_ p: Vec2, _ q: [Double]) -> Double { hypot(p.x - q[0], p.y - q[1]) * u }
        var points = [d(j.hip, lab.hip), d(j.spineMid, lab.spineMid), d(j.neck, lab.neck), d(j.headBase, lab.headBase), d(j.head, lab.head)]
        var scalars = [abs(j.headAngle - lab.headAngle), abs(hairRotation - lab.hairRotation)]
        for i in 0...1 {
            let leg = j.legs[i], labLeg = lab.legs[i], arm = j.arms[i], labArm = lab.arms[i]
            points += [d(leg.knee, labLeg.knee), d(leg.ankle, labLeg.ankle), d(arm.shoulder, labArm.shoulder), d(arm.elbow, labArm.elbow),
                       d(arm.wrist, labArm.wrist), d(arm.hand, labArm.hand)]
            scalars += [abs(leg.pitch - labLeg.pitch), abs(leg.toe - labLeg.toe), abs(leg.miss - labLeg.miss) * u, abs(arm.bow - labArm.bow) * u]
        }
        points += zip(j.tail, lab.tail).map { d($0, $1) }
        scalars += zip(j.tailAngles, lab.tailAngles).map { abs($0 - $1) }
        return (points.max() ?? 0, scalars.max() ?? 0)
    }

    /// A moment as the exporter writes it.
    static func moment(_ frame: Int, _ events: [FigureActionPlayer.Event], _ player: FigureActionPlayer) -> ClipFixture.Moment {
        ClipFixture.Moment(frame: frame, events: events.map { [$0.name, $0.source] }, loco: player.locomotion.rawValue,
                           swaps: Dictionary(uniqueKeysWithValues: player.swaps.map { ($0.key.rawValue, $0.value) }), order: player.frame.order)
    }

    @Test("every scenario: the same timeline, and the joints within 0.01 px", arguments: 0..<17)
    func scenario(_ index: Int) throws {
        let fixture = try Self.fixture.get()
        #expect(fixture.scenarios.count == 17)
        let scenario = fixture.scenarios[index]
        var player = try fixture.player(scenario)
        var timeline: [ClipFixture.Moment] = []
        var lastState = ""
        var samples = scenario.frames.makeIterator()
        var next = samples.next()
        var worstPoint = 0.0, worstScalar = 0.0, worstFrame = -1
        for frame in 0...scenario.lastFrame {
            for call in scenario.calls where call.frame == frame { player.apply(call.call) }
            let events = player.update(by: 1 / scenario.fps)
            let m = Self.moment(frame, events, player)
            let state = "\(m.loco) \(m.swaps.sorted { $0.key < $1.key }) \(m.order ?? "-")"
            if !events.isEmpty || state != lastState {
                timeline.append(m)
                lastState = state
            }
            guard let sample = next, sample.frame == frame else { continue }
            next = samples.next()
            #expect(sample.loco == player.locomotion.rawValue, "\(scenario.name) frame \(frame)")
            #expect(sample.busy == player.isBusy, "\(scenario.name) frame \(frame)")
            #expect(abs(sample.t - player.time) < 1e-7)
            let d = Self.differences(player.frame.joints, hairRotation: player.frame.hairRotation, sample.joints)
            let points = max(d.points, abs(sample.root * RigSkeleton.unit - player.rootX))
            if points > worstPoint { worstPoint = points; worstFrame = frame }
            worstScalar = max(worstScalar, d.scalars, abs(sample.walkShare - player.walkShare))
        }
        #expect(next == nil, "\(scenario.name): frames left unchecked")
        #expect(timeline == scenario.timeline, "\(scenario.name): timeline\n swift \(timeline)\n lab   \(scenario.timeline)")
        #expect(worstPoint < Self.pointTolerance, "\(scenario.name): largest joint difference \(worstPoint) px at frame \(worstFrame)")
        #expect(worstScalar < Self.scalarTolerance, "\(scenario.name): largest scalar difference \(worstScalar)")
        print("\(scenario.name): \(scenario.lastFrame + 1) frames, worst joint \(worstPoint) px, worst scalar \(worstScalar)")
    }

    @Test("the skin (hair follow-through included) lands every lab mesh point within 0.01 px")
    func mesh() throws {
        let fixture = try Self.fixture.get()
        var checked = 0
        for scenario in fixture.scenarios where !scenario.meshes.isEmpty {
            var player = try fixture.player(scenario)
            for frame in 0...scenario.meshes.map(\.frame).max()! {
                for call in scenario.calls where call.frame == frame { player.apply(call.call) }
                player.update(by: 1 / scenario.fps)
                guard let mesh = scenario.meshes.first(where: { $0.frame == frame }) else { continue }
                let skin = FigureSkin(joints: player.frame.joints, flex: player.parameters.flex, hairRotation: player.frame.hairRotation)
                var worst = 0.0
                for part in FigurePart.allCases {
                    let lab = try #require(mesh.parts[part.rawValue]), box = part.artBox
                    let bends = FigureSkin.bends(part, hairBends: true)
                    let nx = bends ? max(2, min(28, Int((box.width / 22).rounded(.up)))) : 1
                    let ny = bends ? max(2, min(28, Int((box.height / 22).rounded(.up)))) : 1
                    #expect(lab.vertices == (nx + 1) * (ny + 1), "\(part)")
                    for row in 0...ny {
                        for column in 0...nx {
                            let k = row * (nx + 1) + column
                            let rest = StripLayout.rest(Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny)), box: box)
                            let placed = bends ? skin.deform(rest, FigureSkin.binding(part, at: rest))
                                : skin.bone(FigureSkin.rigidBone(part)).apply(rest)
                            worst = max(worst, hypot(placed.x - lab.positions[2 * k], placed.y - lab.positions[2 * k + 1]) * RigSkeleton.unit)
                        }
                    }
                }
                #expect(worst < Self.meshTolerance, "\(scenario.name) frame \(frame): largest mesh point difference \(worst) px")
                #expect(abs(player.frame.hairRotation) > 0.05, "\(scenario.name) frame \(frame): the hair should be turning")
                checked += 1
            }
        }
        #expect(checked == 2)
    }

    @Test("stills of every clip at three times match the lab's evalStatic")
    func stills() throws {
        let fixture = try Self.fixture.get()
        let clips = Dictionary(uniqueKeysWithValues: try fixture.clips().map { ($0.name, $0) })
        #expect(fixture.stills.count == 42)
        var worstPoint = 0.0, worstScalar = 0.0
        for still in fixture.stills {
            let clip = try #require(clips[still.clip])
            let p = fixture.parameters(slope: still.slope)
            let frame = FigureActionPlayer.staticFrame(clip, at: still.t, parameters: p, seat: nil, front: still.front)
            let d = Self.differences(frame.joints, hairRotation: 0, still.joints)
            worstPoint = max(worstPoint, d.points)
            worstScalar = max(worstScalar, d.scalars)
            #expect(Dictionary(uniqueKeysWithValues: frame.swaps.map { ($0.key.rawValue, $0.value) }) == still.swaps, "\(still.clip) at \(still.t)")
            #expect(frame.order == still.order, "\(still.clip) at \(still.t)")
        }
        #expect(worstPoint < Self.pointTolerance, "largest still joint difference \(worstPoint) px")
        #expect(worstScalar < Self.scalarTolerance, "largest still scalar difference \(worstScalar)")
        print("stills: worst joint \(worstPoint) px, worst scalar \(worstScalar)")
    }
}
