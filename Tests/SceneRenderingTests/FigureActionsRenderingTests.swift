import FigureRig
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The figure's actions in the renderer (31 October 2026; the figure-animation handoff, backlog item 4): the pose source plays a
/// request's actions with a `FigureActionStage` and leaves every other request as it was; the trigger table plays over the
/// standing posture's breath (on since 4 November 2026); the attachments' images and boxes. Pure logic; tools/figure-rig/app-probe runs the same checks off
/// the Mac, and FigureRigTests the stage itself. The stretch at a focus session's end is `RigPoseSourceStretchTests`'.
@Suite("Figure actions in the renderer")
struct FigureActionsRenderingTests {

    private static let t0 = 800_000_000.0
    /// The drawn pose on the requests' ground.
    private static let drawn: FigurePose = RestPoseProvider.pose(slopeDegrees: SlopeTier.gentle.degrees)

    private static func request(
        posture: Posture = .walking, time: TimeInterval?, actions: FigureActions? = nil, focusEnd: TimeInterval? = nil
    ) -> FigurePoseRequest {
        FigurePoseRequest(
            parameters: SceneSamples.parameters(posture: posture), slopeDegrees: SlopeTier.gentle.degrees, time: time,
            focusEnd: focusEnd, actions: actions
        )
    }

    @Test("A moving request with actions plays them from its first frame; a still stays the walk's still")
    func playsActions() {
        let source = RigPoseSource()
        let actions = FigureActions(program: .clip("sit_down"), freezeAt: nil)
        let first = source.pose(for: Self.request(time: Self.t0, actions: actions))
        let seated = source.pose(for: Self.request(time: Self.t0 + 3.5, actions: actions))
        #expect(seated != first)
        #expect(seated != source.pose(for: Self.request(time: Self.t0 + 3.5)), "not the walk")
        var stage = FigureActionStage(
            program: .clip("sit_down"), parameters: RigPoseSource.parameters(for: Self.request(time: Self.t0)), states: FigureStates.bundled,
            stripTolerance: RigPoseSource.stripTolerance, time: Self.t0
        )
        var budget = RigPoseSource.stripBudget
        budget.advance(&stage, to: Self.t0 + 3.5)
        #expect(budget.isCoarse, "seated: cut coarse")
        #expect(seated == stage.pose(stripTolerance: budget.tolerance), "the stage's pose within the budget")
        #expect(source.pose(for: Self.request(time: nil, actions: actions)) == source.pose(for: Self.request(time: nil)), "still")
        for posture in [Posture.standing, .reading] {
            #expect(source.pose(for: Self.request(posture: posture, time: Self.t0 + 4, actions: actions)) != Self.drawn)
        }
        // A preview plays over the stretch after a focus session too. Its stage starts at the preview's first request, as
        // `source`'s did at t0: a fresh source asked first at t0 + 3.5 would draw the clip's first frame there.
        let previewed = RigPoseSource()
        _ = previewed.pose(for: Self.request(time: Self.t0, actions: actions))
        let stretching = previewed.pose(for: Self.request(time: Self.t0 + 3.5, actions: actions, focusEnd: Self.t0 + 2))
        #expect(stretching == seated, "the preview's frame, not the stretch's")
    }

    @Test("Without actions the walk and its stretch are as before; running runs, resting and reading sit down on the ground; the product's tables are on")
    func unchanged() {
        let plain = RigPoseSource()
        let reference = RigPoseSource()
        for k in 0..<30 {
            let time = Self.t0 + Double(k) / 30
            #expect(plain.pose(for: Self.request(time: time)) == reference.pose(for: Self.request(time: time)))
        }
        // 9 November 2026 (Roger: "现在首页还是没在动，你尝试让它动起来我看看", "全面开干", "继续优化"): no posture draws the still
        // stride any more. Running runs (not the walk), resting and reading sit down on the ground (not the standing breath).
        for posture in Posture.allCases {
            #expect(RigPoseSource().pose(for: Self.request(posture: posture, time: Self.t0 + 2)) != Self.drawn, "\(posture) moves")
        }
        #expect(plain.pose(for: Self.request(posture: .running, time: Self.t0 + 4, focusEnd: Self.t0 + 1.5)) != Self.drawn, "running runs")
        #expect(RigPoseSource().pose(for: Self.request(posture: .running, time: Self.t0 + 2))
                != RigPoseSource().pose(for: Self.request(time: Self.t0 + 2)), "running is not the walk")
        let standing = RigPoseSource().pose(for: Self.request(posture: .standing, time: Self.t0 + 2))
        for posture in [Posture.reading, .resting] {
            #expect(RigPoseSource().pose(for: Self.request(posture: posture, time: Self.t0 + 2)) != standing, "\(posture) sits down, it does not stand and breathe")
        }
        #expect(FigurePoseSources.triggers == .recommended, "Roger turned the recommended tables on (4 and 9 November 2026)")
    }

    @Test("Triggers on: a session's end is one stretch, the walk's while it walks, the table's cue while it stands")
    func oneStretchPerSession() {
        let end = Self.t0 + 1
        // Walking: the walk's stretch, with or without the table; and no cue left for a stage when the figure stops soon after.
        let withTable = RigPoseSource(triggers: .recommended), without = RigPoseSource()
        for k in 0...20 {
            let time = end + Double(k) / 10
            #expect(withTable.pose(for: Self.request(time: time, focusEnd: end)) == without.pose(for: Self.request(time: time, focusEnd: end)))
        }
        let quiet = RigPoseSource(triggers: .recommended)
        let stood = Self.request(posture: .standing, time: end + 3, focusEnd: end)
        #expect(withTable.pose(for: stood) == quiet.pose(for: Self.request(posture: .standing, time: end + 3)), "no second stretch")
        // Standing: the table's focusEnded clip (the stretch) plays from the end, as the cue asks.
        let standing = RigPoseSource(triggers: .recommended), idle = RigPoseSource(triggers: .recommended)
        _ = standing.pose(for: Self.request(posture: .standing, time: end - 0.5))
        _ = idle.pose(for: Self.request(posture: .standing, time: end - 0.5))
        let stretched = standing.pose(for: Self.request(posture: .standing, time: end + 1.5, focusEnd: end))
        #expect(stretched != idle.pose(for: Self.request(posture: .standing, time: end + 1.5)), "the stage stretches")
    }

    @Test("Triggers on: the table plays over the standing posture's breath; the walk is still the walk; the still is the breath's")
    func triggersOn() {
        let source = RigPoseSource(triggers: .recommended)
        let standing = source.pose(for: Self.request(posture: .standing, time: Self.t0))
        #expect(standing != Self.drawn)
        #expect(source.actions(for: Self.request(posture: .standing, time: Self.t0)) == nil, "no actions: the posture plays")
        guard case .clips(let breath) = source.plan(for: Self.request(posture: .standing, time: nil)),
              let clip = FigureClipLibrary.bundled[breath.stillClip] else {
            Issue.record("standing plays bundled clips")
            return
        }
        let program: FigureActionStage.Program = .posture(breath, triggers: .recommended)
        #expect(source.source(for: Self.request(posture: .standing, time: Self.t0)) == .posture(
            RigPoseSource.parameters(for: Self.request(posture: .standing, time: Self.t0)), FigureActions(program: program, freezeAt: nil)))
        #expect(source.actions(for: Self.request(posture: .walking, time: Self.t0)) == nil)
        #expect(source.pose(for: Self.request(time: Self.t0 + 1)) == RigPoseSource().pose(for: Self.request(time: Self.t0 + 1)))
        let still = Self.request(posture: .standing, time: nil)
        let expected = FigureActionPlayer.still(of: clip, at: breath.stillAt, parameters: RigPoseSource.parameters(for: still),
                                                stripTolerance: RigPoseSource.stripTolerance).pose
        #expect(source.pose(for: still) == expected, "a still stays a still: the breath's first frame, the stand")
    }

    @Test("Attachments: a hidden part draws nothing, a bundled attachment its own image and rect, any other its part's")
    func attachmentArt() {
        let all = Set(FigurePartArt.attachmentKeys)
        // The eyes cut from her lid stroke and the hands tools/art_fill.py derives from hers (round 6); the hands' other shapes are
        // copies of the drawn hand and have no image.
        #expect(all == ["features@eyesHalf", "features@eyesClosed", "eye_hi@eyesHalf", "hand_near@open", "hand_near@fist",
                        "hand_near@scratch", "hand_near@hold", "hand_far@fist", "hand_far@scratch"])
        let half = PartPose(part: .features, strips: [], attachment: "eyesHalf")
        #expect(FigurePartArt.drawnAttachment(half, available: all) == "features@eyesHalf")
        #expect(FigurePartArt.drawnAttachment(half, available: []) == nil, "an image that did not load: the part's own")
        #expect(FigurePartArt.drawnAttachment(PartPose(part: .handNear, strips: [], attachment: "palm_up"), available: all) == nil)
        #expect(FigurePartArt.drawnAttachment(PartPose(part: .handNear, strips: [], attachment: "scratch"), available: all) == "hand_near@scratch")
        #expect(FigurePartArt.drawnAttachment(PartPose(part: .eyeHighlight, strips: [], attachment: PartPose.hidden), available: all) == nil)
        #expect(FigurePartArt.imageRect(.features, attachment: "features@eyesHalf") == FigurePartArt.imageRect(.features))
        #expect(FigurePartArt.imageRect(.features, attachment: nil) == FigurePartArt.imageRect(.features))
        #expect(FigurePartArt.imageRect(.handNear, attachment: "features@eyesHalf") == FigurePartArt.imageRect(.handNear))
        #expect(FigurePartArt.imageRect(.handNear, attachment: "hand_near@open") != FigurePartArt.imageRect(.handNear), "its own box")
        for key in all {
            let attachment = FigurePartArt.attachment(key)
            #expect(attachment?.isStandIn == true, "\(key)")
            #expect(attachment.map { PartPose.attachmentKey($0.part, String(key.split(separator: "@")[1])) } == key)
        }
        let u = FigurePartArt.union(RigRect(x: 0, y: 0, width: 10, height: 10), RigRect(x: -2, y: 5, width: 4, height: 9))
        #expect(u == RigRect(x: -2, y: 0, width: 12, height: 14))
    }

    @Test("Every attachment image is in the package (its name has an @), decodes, and has its table's pixel size")
    @MainActor
    func attachmentImages() throws {
        for key in FigurePartArt.attachmentKeys {
            let image = try #require(WatercolorArt.image(attachment: key), "\(key)")
            let entry = try #require(FigurePartArt.attachment(key)?.entry)
            #expect(image.width == entry.image.width && image.height == entry.image.height, "\(key)")
        }
        #expect(WatercolorFigure.attachmentImages.count == FigurePartArt.attachmentKeys.count)
    }
}
