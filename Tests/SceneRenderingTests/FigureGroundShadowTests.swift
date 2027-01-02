import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The pool of ground pigment under the figure (picture 2, 10 November 2026): where it lies follows from the pose's contact
/// with the ground and from where its weight is, then from the light. Foundation and FigureRig only: this file also runs on
/// Linux (`tools/linux-check/Package.swift.linux`).
@Suite("The figure's ground shadow")
struct FigureGroundShadowTests {

    private typealias Rule = FigureGroundShadow.Rule
    /// The reference figure's height (PSD px).
    private static let height: Double = 1168
    /// The contact is read at steps this long: a stretch of ground is measured to within one of them at each end.
    private static let step: Double = height * Rule.coverStep

    /// A level strip `width` wide from `x`, its lowest edge `lift` over the ground line (negative: under it).
    private static func strip(x: Double, width: Double, lift: Double, tall: Double = 80) -> StripPose {
        StripPose(
            source: RigRect(x: 0, y: 0, width: width, height: tall),
            transform: RigAffine(a: 1, b: 0, c: 0, d: 1, tx: x, ty: -lift - tall)
        )
    }

    private static func pose(near: [StripPose], far: [StripPose] = [], hidden: [StripPose] = []) -> FigurePose {
        FigurePose(parts: [
            PartPose(part: .shoeFar, strips: far), PartPose(part: .shoeNear, strips: near),
            PartPose(part: .handNear, strips: hidden, attachment: PartPose.hidden),
        ])
    }

    private static func pool(_ pose: FigurePose, slope: Double = 0) -> FigureGroundShadow {
        FigureGroundShadow.pool(under: pose, slopeDegrees: slope, bodyHeight: height)
    }

    private static func cover(_ pose: FigurePose, slope: Double = 0) -> FigureGroundShadow.Cover {
        FigureGroundShadow.cover(of: pose, slopeDegrees: slope, bodyHeight: height)
    }

    @Test("Contact is full at and under the contact line, none from the band's top up, and falls steadily between")
    func contactBand() {
        let h = Self.height
        #expect(FigureGroundShadow.contact(height: Rule.contactFull * h, bodyHeight: h) == 1)
        #expect(FigureGroundShadow.contact(height: -0.036 * h, bodyHeight: h) == 1, "a planted shoe's lowest corner")
        #expect(FigureGroundShadow.contact(height: Rule.contactNone * h, bodyHeight: h) == 0)
        #expect(FigureGroundShadow.contact(height: 0.4 * h, bodyHeight: h) == 0, "a hanging hand")
        let middle = (Rule.contactFull + Rule.contactNone) / 2 * h
        #expect(isApproximatelyEqual(FigureGroundShadow.contact(height: middle, bodyHeight: h), 0.5, tolerance: 1e-12))
        var last = 1.0
        for step in 0...100 {
            let value = FigureGroundShadow.contact(height: (Rule.contactFull + (Rule.contactNone - Rule.contactFull) * Double(step) / 100) * h, bodyHeight: h)
            #expect(value <= last + 1e-12)
            last = value
        }
        #expect(FigureGroundShadow.contact(height: .nan, bodyHeight: h) == 0)
        #expect(FigureGroundShadow.contact(height: 0, bodyHeight: 0) == 0)
    }

    @Test("The ground in contact is counted once, by the pose's lowest point over it; hidden parts count for nothing")
    func cover() {
        let planted = -0.036 * Self.height
        // Two planted shoes that overlap: 150 wide from −60 and 150 wide from 20.
        let both = Self.cover(Self.pose(near: [Self.strip(x: 20, width: 150, lift: planted)], far: [Self.strip(x: -60, width: 150, lift: planted)]))
        #expect(isApproximatelyEqual(both.weight, 230, tolerance: Self.step) && both.contact == 1)
        #expect(isApproximatelyEqual(both.center, 55, tolerance: 1e-9), "between the two shoes' middles, 15 and 95")
        // The near shoe half lifted: it counts for half where the far shoe does not lie under it, the planted one holds the
        // contact, and the middle moves toward the planted one.
        let half = (Rule.contactFull + Rule.contactNone) / 2 * Self.height
        let one = Self.cover(Self.pose(near: [Self.strip(x: 20, width: 150, lift: half)], far: [Self.strip(x: -60, width: 150, lift: planted)]))
        #expect(isApproximatelyEqual(one.weight, 150 + 0.5 * 80, tolerance: 1.5 * Self.step), "the far shoe whole, the 80 px the near shoe alone covers by half")
        #expect(one.contact == 1 && one.center < both.center && one.center > 15)
        // Both half lifted: no contact is stronger than a half.
        let none = Self.cover(Self.pose(near: [Self.strip(x: 20, width: 150, lift: half)], far: [Self.strip(x: -60, width: 150, lift: half)]))
        #expect(isApproximatelyEqual(none.contact, 0.5, tolerance: 1e-12) && isApproximatelyEqual(none.weight, 115, tolerance: Self.step))
        // A shoe high in the air touches nothing, and is still where the figure is; a hidden part on the ground is nothing.
        let flying = Self.cover(Self.pose(near: [Self.strip(x: 20, width: 150, lift: 0.3 * Self.height)], hidden: [Self.strip(x: 400, width: 90, lift: planted)]))
        #expect(flying.weight == 0 && flying.contact == 0 && isApproximatelyEqual(flying.center, 95, tolerance: 1e-9))
        #expect(Self.cover(FigurePose(parts: [])) == FigureGroundShadow.Cover(weight: 0, center: 0, contact: 0))
        // On a slope the ground line rises the way the figure walks: a strip standing on it is planted, a level one ahead of the
        // ground point is under the line there.
        let tangent = tan(18 * Double.pi / 180)
        let uphill = Self.pose(near: [Self.strip(x: 200, width: 100, lift: 250 * tangent + planted)])
        #expect(Self.cover(uphill, slope: 18).contact == 1)
        #expect(Self.cover(uphill, slope: 0).contact < 1)
    }

    @Test("The contact does not change with how a part is cut into strips, and a leaning strip touches only where it is low")
    func cuts() {
        let planted = -0.036 * Self.height
        /// A strip 400 long whose lowest edge rises from the ground at 0 to `rise` of the height at 400, in `pieces` strips.
        func leaning(pieces: Int, rise: Double) -> FigurePose {
            let slope = rise * Self.height / 400
            let cut: [StripPose] = (0..<pieces).map { piece in
                StripPose(
                    source: RigRect(x: 400 * Double(piece) / Double(pieces), y: 0, width: 400 / Double(pieces), height: 80),
                    transform: RigAffine(a: 1, b: -slope, c: 0, d: 1, tx: 0, ty: -planted - 80)
                )
            }
            return Self.pose(near: cut)
        }
        let whole = Self.cover(leaning(pieces: 1, rise: 0.2)), cut = Self.cover(leaning(pieces: 4, rise: 0.2))
        #expect(isApproximatelyEqual(whole.weight, cut.weight, tolerance: 1e-9) && whole.contact == 1 && cut.contact == 1)
        // In full contact up to 0.026 of the height (52 px along), in none from 0.136 (272 px): 52 px and the eased half of 220.
        #expect(isApproximatelyEqual(whole.weight, 52 + 110, tolerance: 2 * Self.step), "\(whole.weight)")
        // The middle counts each strip by how low its own middle is, so the cut's lies toward the low end.
        #expect(isApproximatelyEqual(whole.center, 200, tolerance: 1e-9) && cut.center < whole.center && cut.center > 150)
        // A level part's middle is the same however it is cut.
        let level = Self.cover(leaning(pieces: 1, rise: 0)), levelCut = Self.cover(leaning(pieces: 5, rise: 0))
        #expect(isApproximatelyEqual(level.center, levelCut.center, tolerance: 1e-9) && isApproximatelyEqual(level.weight, levelCut.weight, tolerance: 1e-9))
    }

    @Test("The pool keeps one size while a foot is planted, is longer under a body on the ground, and smaller and lighter with nothing on it")
    func poolFollowsTheContact() {
        let h = Self.height
        let planted = -0.036 * h
        let standing = Self.pool(Self.pose(near: [Self.strip(x: 20, width: 150, lift: planted)], far: [Self.strip(x: -60, width: 150, lift: planted)]))
        #expect(standing.strength == 1 && isApproximatelyEqual(standing.center, 55, tolerance: 1e-9), "under the two shoes")
        #expect(isApproximatelyEqual(standing.length, h * Rule.lengthBase, tolerance: 1e-9))
        #expect(isApproximatelyEqual(standing.depth, h * Rule.depth, tolerance: 1e-9))
        // A step: one shoe planted, the other passing over the ground ahead of it. The pool keeps its size and its strength,
        // and lies between the two, nearer the planted shoe (whose middle is at 15; the other's at 275).
        let stepping = Self.pool(Self.pose(near: [Self.strip(x: 200, width: 150, lift: 0.06 * h)], far: [Self.strip(x: -60, width: 150, lift: planted)]))
        #expect(stepping.length == standing.length && stepping.depth == standing.depth && stepping.strength == 1)
        #expect(stepping.center > 15 && stepping.center < (15 + 275) / 2, "\(stepping.center)")
        // Both feet leaving the ground (a leap): lighter, shallower and smaller, down to a faint small pool with nothing near
        // the ground, still between the feet.
        let leaving = Self.pool(Self.pose(near: [Self.strip(x: 200, width: 150, lift: 0.045 * h)], far: [Self.strip(x: -200, width: 150, lift: 0.045 * h)]))
        #expect(leaving.strength < 1 && leaving.strength > Rule.strengthLifted)
        #expect(leaving.length < standing.length && leaving.depth < standing.depth)
        let flight = Self.pool(Self.pose(near: [Self.strip(x: 200, width: 150, lift: 0.3 * h)], far: [Self.strip(x: -200, width: 150, lift: 0.35 * h)]))
        #expect(flight.strength == Rule.strengthLifted && flight.length == h * Rule.lengthBase * Rule.lengthLifted)
        #expect(flight.depth == h * Rule.depth * Rule.depthLifted)
        #expect(flight.center > -125 && flight.center < 275 && flight.length < leaving.length && flight.strength < leaving.strength)
        // A wide body on the ground (a seated figure's seat, thighs and shoes) leaves a wide pool: no posture is named.
        let seated = Self.pool(Self.pose(near: [Self.strip(x: -150, width: 700, lift: -0.01 * h)]))
        #expect(isApproximatelyEqual(seated.length, 700 + Rule.lengthMargin * h, tolerance: Self.step) && seated.length > standing.length)
        #expect(seated.strength == 1 && isApproximatelyEqual(seated.center, 200, tolerance: 1e-9))
        // Another body's pool is its own size: the same pose at 0.7 of the scale gives the same pool at 0.7.
        let small = FigureGroundShadow.pool(
            under: Self.pose(near: [Self.strip(x: 14, width: 105, lift: planted * 0.7, tall: 56)], far: [Self.strip(x: -42, width: 105, lift: planted * 0.7, tall: 56)]),
            slopeDegrees: 0, bodyHeight: h * 0.7
        )
        #expect(isApproximatelyEqual(small.length, standing.length * 0.7, tolerance: 1e-9) && isApproximatelyEqual(small.depth, standing.depth * 0.7, tolerance: 1e-9))
        #expect(isApproximatelyEqual(small.center, standing.center * 0.7, tolerance: 1e-9) && small.strength == standing.strength)
    }

    @Test("The pool never jumps: a strip coming down to the ground, or leaving it, changes it little by little")
    func continuity() {
        let h = Self.height
        let planted = -0.036 * h
        /// The pools as `moving` (strips by their lift) comes down from 0.15 of the height to the ground in steps of 0.0005.
        func descent(beside still: [StripPose], _ moving: (Double) -> [StripPose]) -> [FigureGroundShadow] {
            (0...400).map { step in Self.pool(Self.pose(near: moving((0.15 - 0.0005 * Double(step)) * h), far: still)) }
        }
        let cases: [(name: String, pools: [FigureGroundShadow])] = [
            ("a shoe beside a planted one", descent(beside: [Self.strip(x: -60, width: 150, lift: planted)]) { [Self.strip(x: 200, width: 150, lift: $0)] }),
            ("a shoe over a planted one", descent(beside: [Self.strip(x: -60, width: 150, lift: planted)]) { [Self.strip(x: 20, width: 150, lift: $0)] }),
            ("both shoes", descent(beside: []) { [Self.strip(x: 200, width: 150, lift: $0), Self.strip(x: -200, width: 150, lift: $0 + 0.01 * h)] }),
            ("a body lying down", descent(beside: [Self.strip(x: -60, width: 150, lift: planted)]) { [Self.strip(x: -150, width: 700, lift: $0)] }),
        ]
        for (name, pools) in cases {
            #expect(pools.first != pools.last, "\(name): the descent changes the pool")
            for (before, after) in zip(pools, pools.dropFirst()) {
                #expect(abs(after.strength - before.strength) < 0.005, "\(name): strength")
                #expect(abs(after.length - before.length) < 0.005 * h, "\(name): length")
                #expect(abs(after.depth - before.depth) < 0.0005 * h, "\(name): depth")
                #expect(abs(after.center - before.center) < 0.002 * h, "\(name): the middle")
            }
        }
    }

    @Test("The light moves the pool away from the sky's piece, lengthens and softens it at dusk, all but removes it at night; cloud and rain spread it")
    func light() {
        let pool = FigureGroundShadow(center: 10, length: 400, depth: 70, strength: 1)
        func lit(_ side: Double, glow: Double = 0, night: Double = 0, _ weather: Weather? = .clear) -> FigureGroundShadow {
            pool.lit(by: FigureGroundShadow.Light(side: side, glow: glow, night: night, weather: weather))
        }
        let day = lit(1)
        #expect(isApproximatelyEqual(day.center, 10 - Rule.dayShift * 400, tolerance: 1e-9), "the light ahead: the pool lies behind")
        #expect(isApproximatelyEqual(lit(-1).center, 10 + Rule.dayShift * 400, tolerance: 1e-9), "the light behind: the pool lies ahead")
        #expect(day.length == 400 && day.depth == 70 && day.strength == 1)
        #expect(isApproximatelyEqual(day.opacity, Rule.opacity, tolerance: 1e-12))
        let dusk = lit(1, glow: 1)
        #expect(isApproximatelyEqual(dusk.length, 400 * (1 + Rule.glowStretch), tolerance: 1e-9))
        #expect(isApproximatelyEqual(dusk.strength, 1 - Rule.glowSoftening, tolerance: 1e-12))
        // The near end stays where the day's was: all the added length lies away from the light.
        #expect(isApproximatelyEqual(dusk.center + dusk.length / 2, day.center + day.length / 2, tolerance: 1e-9))
        let night = lit(1, night: 1)
        #expect(night.center == 10 && night.length == 400 && isApproximatelyEqual(night.strength, Rule.nightStrength, tolerance: 1e-12))
        let cloudy = lit(1, .cloudy)
        #expect(isApproximatelyEqual(cloudy.center, 10 - Rule.cloudyDirection * Rule.dayShift * 400, tolerance: 1e-9))
        #expect(isApproximatelyEqual(cloudy.strength, Rule.cloudyStrength, tolerance: 1e-12))
        for (weather, strength) in [(Weather.rain, Rule.rainStrength), (nil, Rule.blankStrength)] as [(Weather?, Double)] {
            let spread = lit(1, glow: 1, weather)
            #expect(spread.center == 10 && spread.length == 400, "no direction under rain or a blank sky")
            #expect(isApproximatelyEqual(spread.strength, strength * (1 - Rule.glowSoftening), tolerance: 1e-12))
        }
        #expect(FigureGroundShadow(center: 0, length: 1, depth: 1, strength: 5).opacity == 1)
    }

    @Test("The pool halfway between two lies between them in all its numbers, whichever of the two it is asked of")
    func halfwayBetweenTwo() {
        let h = Self.height
        let planted = -0.036 * h
        let stands = Self.pool(Self.pose(near: [Self.strip(x: 20, width: 150, lift: planted)], far: [Self.strip(x: -60, width: 150, lift: planted)]))
        let sits = Self.pool(Self.pose(near: [Self.strip(x: -150, width: 700, lift: -0.01 * h)]))
        let between = stands.halfway(to: sits)
        #expect(between == sits.halfway(to: stands) && stands.halfway(to: stands) == stands)
        #expect(between.length > stands.length && between.length < sits.length)
        #expect(isApproximatelyEqual(between.length - stands.length, sits.length - between.length, tolerance: 1e-9))
        #expect(isApproximatelyEqual(between.center * 2, stands.center + sits.center, tolerance: 1e-9))
        #expect(between.depth == stands.depth && between.strength == 1, "both touch the ground with all they have")
    }

    @Test("On the coast's path the pool of a still lies flat on both sides of the line and holds the shoe he stands on, whatever the light")
    func onThePath() {
        let h = Self.height
        // Home's drawn figure takes one pool for his whole walk, the still's (`WatercolorFigureLayer.framesFigure`), so it has to hold
        // every place the planted shoe comes to: its middle, to within a hundredth of his height (2 pt) as the heel touches or the toe leaves.
        for slope in [-6.0, 0, 11, 18] {
            var parameters = WalkParameters()
            parameters.slopeDegrees = slope
            let still = Self.pool(FigureRig.settledPose(phase: 0, parameters: parameters), slope: slope)
            var rig = FigureRig(parameters: parameters)
            let settled: Double = Double(FigureRig.warmUpCycles) * parameters.cycleDuration
            var shoes: [Double] = []
            for step in 0...60 {
                rig.advance(to: settled + Double(step) / 60 * parameters.cycleDuration)
                for part in rig.pose().parts where part.part == .shoeNear || part.part == .shoeFar {
                    let shoe = Self.cover(FigurePose(parts: [part]), slope: slope)
                    if shoe.contact == 1 { shoes.append(shoe.center) }
                }
            }
            for (side, glow, night) in [(-1.0, 0.0, 0.0), (1, 0, 0), (-1, 1, 0), (1, 1, 0), (-1, 0, 1)] {
                let lit = still.lit(by: FigureGroundShadow.Light(side: side, glow: glow, night: night, weather: .clear))
                let path = lit.onPath
                let at = "\(slope)°, side \(side), glow \(glow), night \(night)"
                #expect(path.strength == lit.strength, "\(at): the light's strength")
                // Seen a little from above it is about eight times as long as deep; half of its depth lies above the line.
                #expect(path.length > lit.length && path.length > 7 * path.depth && path.length < 10 * path.depth, "\(at)")
                for shoe in shoes {
                    #expect(abs(shoe - path.center) < path.length / 2 + 0.01 * h, "\(at): a shoe at \(shoe / h), the pool at \(path.center / h)")
                }
            }
            #expect((shoes.max() ?? 0) - (shoes.min() ?? 0) > 0.3 * h, "\(slope)°")
        }
        // A seated body's is as much longer as its pool is.
        let seated = Self.pool(Self.pose(near: [Self.strip(x: -150, width: 700, lift: -0.01 * h)])).onPath
        #expect(isApproximatelyEqual(seated.length, (700 + Rule.lengthMargin * h) * Rule.pathReach, tolerance: 2 * Self.step))
        #expect(isApproximatelyEqual(seated.depth, seated.length * Rule.pathDepth, tolerance: 1e-9))
    }

    @Test("Through the skeleton's walk the pool keeps its size and strength, holds the planted shoes, and lies still")
    func throughTheWalk() {
        let h = Self.height
        for slope in [-6.0, 0, 11, 18] {
            var parameters = WalkParameters()
            parameters.slopeDegrees = slope
            // One rig walked through a cycle after its springs have settled, as the app's clock walks it.
            var rig = FigureRig(parameters: parameters)
            let settled: Double = Double(FigureRig.warmUpCycles) * parameters.cycleDuration
            var last: FigureGroundShadow?
            var first = Double.infinity, furthest = -Double.infinity
            var shoeFirst = Double.infinity, shoeFurthest = -Double.infinity
            for step in 0...120 {
                rig.advance(to: settled + Double(step) / 120 * parameters.cycleDuration)
                let pose = rig.pose()
                let pool = Self.pool(pose, slope: slope)
                let at = "\(slope)° phase \(step)"
                // A walk always has a foot on the ground (as the weight passes from one to the other, both within a thousandth
                // of full contact), and its two feet cover less than the standing pool's length.
                #expect(pool.strength > 0.999, "\(at): strength \(pool.strength)")
                #expect(isApproximatelyEqual(pool.length, h * Rule.lengthBase, tolerance: 0.001 * h), "\(at): length \(pool.length / h)")
                #expect(isApproximatelyEqual(pool.depth, h * Rule.depth, tolerance: 0.0002 * h), "\(at): depth \(pool.depth / h)")
                // Every planted shoe stands in the pool: its middle lies between the pool's ends.
                for part in pose.parts where part.part == .shoeNear || part.part == .shoeFar {
                    let shoe = Self.cover(FigurePose(parts: [part]), slope: slope)
                    guard shoe.contact == 1 else { continue }
                    #expect(abs(shoe.center - pool.center) < pool.length / 2, "\(at): \(part.part) at \(shoe.center / h), the pool at \(pool.center / h)")
                    shoeFirst = min(shoeFirst, shoe.center)
                    shoeFurthest = max(shoeFurthest, shoe.center)
                }
                if let last {
                    // 1/120 of a cycle is about a quarter of a frame at 30 fps. The fastest step is the heel strike's (0.0059 of the height
                    // on the level, about 1 pt on Home's figure), inside a total travel of 0.03.
                    #expect(abs(pool.center - last.center) < 0.0075 * h, "\(at): the middle jumps by \((pool.center - last.center) / h)")
                }
                first = min(first, pool.center)
                furthest = max(furthest, pool.center)
                last = pool
            }
            // The planted shoes travel a third of the height under the figure; the pool's middle stays within 0.025 of it
            // either way.
            #expect(shoeFurthest - shoeFirst > 0.3 * h, "\(slope)°: the planted shoes travel \((shoeFurthest - shoeFirst) / h)")
            #expect(furthest - first < 0.05 * h, "\(slope)°: the pool's middle travels \((furthest - first) / h)")
        }
    }
}
