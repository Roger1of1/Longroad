import Foundation
import Testing
@testable import FigureRig

/// Every body's paint moves without a kink (26 November 2026; Roger on TestFlight, of the grown-up on Home: "走路的时候会非常地
/// …抖动卡顿", he shakes and stutters as he walks, and the older man walks fine). The grown-up's coat traded thighs within one
/// 240 Hz step as his knees passed (`FigureSkin.skirtCross` was 0.08 lab units), so each edge of the coat reversed in a step while
/// the two thighs swung opposite ways: its back hem corner came forward 100 PSD px in a 30 fps frame and went back 32 px in the
/// next. The walk's own checks (`WalkMotionTests.noKinks`) read the reference's joints only, and the coat's goldens hold the
/// Swift to the lab, which had the same rule, so nothing caught it.
///
/// The check: every vertex of every slot a body draws (its own images, placed as `CharacterGoldenTests.meshes` places them),
/// stepped at 240 Hz through a cycle of its walk and of the run on each slope, measured as the lab's motion check measures a joint
/// (`tools/check_motion.js`, `WalkMotionTests.motionCheck`): the largest change of velocity between steps over the median one.
/// A part may move fast, but no faster to turn than the legs that move it: its worst vertex within a quarter more than the worst
/// vertex of the body's own thighs and shins, and those within `legsCeiling`. The shoes, the toes and a held cane with the hand
/// and forearm on it are left out: they stop on the ground by design. Before the fix the coat measured 31 to 73 against the legs'
/// 8 to 14; after it, 7 to 8.
@Suite("Every body's walk and run without a kink")
struct BodyMotionTests {
    static let bodies: [String] = [FigureBodyCatalog.referenceEntry.id] + FigureBodyCatalog.bundled.entries.dropFirst().map(\.id)
    static let slopes: [Double] = [-6, 0, 11, 18]
    static let cases: [(body: String, run: Bool, slope: Double)] = bodies.flatMap { body in
        [false, true].flatMap { run in slopes.map { (body, run, $0) } }
    }

    static func body(_ id: String) -> FigureBody {
        id == FigureBodyCatalog.referenceEntry.id ? .reference : FigureBody.bundled(id)!
    }

    /// The lab's kink measure of a point's track: the largest change of velocity between steps over the median one.
    static func kink(_ track: [Vec2]) -> Double {
        var jumps: [Double] = []
        for i in 1..<(track.count - 1) {
            let a = track[i - 1], b = track[i], c = track[i + 1]
            jumps.append(hypot(a.x - 2 * b.x + c.x, a.y - 2 * b.y + c.y))
        }
        jumps.sort()
        return jumps[jumps.count - 1] / (jumps[jumps.count >> 1] + 1e-9)
    }

    /// A slot's mesh grid: rest points and how each is placed on a skin.
    struct Mesh {
        let name: String
        let rest: [Vec2]
        let place: (FigureSkin, Vec2) -> Vec2
    }

    /// The slots `body` draws by default (`SlotSkin.layOut`), each as the lab's mesh grid over its default image.
    static func meshes(_ body: FigureBody) -> [Mesh] {
        let K = body.skeleton
        return SlotSkin.layOut(levels: StripLayout.defaultLevels, hairBends: false, art: body.art, skeleton: K).compactMap { slot in
            guard let box = body.art.image(slot.defaultImage.key)?.box else { return nil }
            let rule = SlotSkin.rule(slot.slot, hairBends: false, art: body.art)
            let (nx, ny) = SlotPoseTests.grid(rule, box)
            var rest: [Vec2] = []
            for row in 0...ny {
                for column in 0...nx {
                    rest.append(StripLayout.rest(Vec2(x: box.width * Double(column) / Double(nx), y: box.height * Double(row) / Double(ny)), box: box))
                }
            }
            let place: (FigureSkin, Vec2) -> Vec2
            switch rule {
            case .rigid(let bone): place = { skin, p in skin.bone(bone).apply(p) }
            case .part(let part):
                place = FigureSkin.bends(part) ? { skin, p in skin.deform(p, FigureSkin.binding(part, at: p, K)) }
                    : { skin, p in skin.bone(FigureSkin.rigidBone(part)).apply(p) }
            case .waist: place = { skin, p in skin.deform(p, SlotSkin.waistBinding(at: p, K)) }
            case .hair: place = { skin, p in skin.deform(p, FigureSkin.hairBinding(at: p, K)) }
            case .skirt: place = { skin, p in skin.deform(p, SlotSkin.skirtBinding(at: p, box: box, K)) }
            }
            return Mesh(name: slot.defaultImage.key, rest: rest, place: place)
        }
    }

    /// The slots in contact with the ground, which stop on it by design (a heel strikes, a cane's tip plants): the shoes and the toes,
    /// and a held prop with the hand and forearm that hold it.
    static func touchesGround(_ name: String, holds: Bool) -> Bool {
        let slot = String(name.prefix { $0 != "." })
        return slot.hasPrefix("shoe") || slot.hasPrefix("toe") || (holds && ["cane", "hand_near", "farm_near"].contains(slot))
    }

    /// The legs' own meshes, which move everything else: the yardstick.
    static func isLeg(_ name: String) -> Bool { name.hasPrefix("thigh") || name.hasPrefix("shin") }

    /// The legs' worst kink measure on any body, gait and slope, measured on 26 November 2026 (14.7, the reference's near thigh on
    /// the steep walk), and a quarter more.
    static let legsCeiling = 18.0

    @Test("no part turns faster than the legs that move it: every slot's worst vertex within the legs' kink measure (+25 %)",
          arguments: cases.indices)
    func noKinks(_ index: Int) {
        let c = Self.cases[index], body = Self.body(c.body), K = body.skeleton
        var parameters = body.walking(WalkParameters(slopeDegrees: c.slope))
        if c.run { parameters.gait = .run }
        var rig = FigureRig(parameters: parameters, body: body)
        let start = 4.0, dt = 1 / FigureRig.stepRate
        rig.advance(to: start)
        let meshes = Self.meshes(body)
        var tracks: [[[Vec2]]] = meshes.map { Array(repeating: [], count: $0.rest.count) }
        // A cycle and a little more: the legs pass each other at least twice.
        let steps = Int((parameters.cycleDuration * 1.1 / dt).rounded(.up))
        for step in 0...steps {
            rig.advance(to: start + Double(step) * dt)
            let j = rig.skeleton(), skin = FigureSkin(joints: j, flex: parameters.flex, skeleton: K), toFigure = j.toFigure
            for (m, mesh) in meshes.enumerated() {
                for (k, p) in mesh.rest.enumerated() { tracks[m][k].append(toFigure.apply(mesh.place(skin, p))) }
            }
        }
        let name = "\(c.body) \(c.run ? "run" : "walk") \(c.slope)°"
        let kinks: [(name: String, kink: Double)] = meshes.indices.map { (meshes[$0].name, tracks[$0].map(Self.kink).max()!) }
        let legs = kinks.filter { Self.isLeg($0.name) }.map(\.kink).max() ?? 0
        #expect(kinks.filter { Self.isLeg($0.name) }.count == 4, "\(name): the thighs and shins")
        #expect(legs <= Self.legsCeiling, "\(name): the legs' meshes turn with a kink of \(legs)")
        var worst = (kink: 0.0, slot: "")
        for (slot, kink) in kinks where !Self.isLeg(slot) && !Self.touchesGround(slot, holds: K.hold != nil) {
            if kink > worst.kink { worst = (kink, slot) }
            #expect(kink <= legs * 1.25, "\(name): \(slot) turns with a kink of \(kink), the legs' \(legs)")
        }
        print("BODYKINK \(name): worst \(worst.slot) \(worst.kink), the legs' \(legs), \(meshes.count) slots")
    }
}
