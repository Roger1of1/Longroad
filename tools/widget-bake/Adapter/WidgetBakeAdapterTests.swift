// Tests for the widget bake's adapter. Run with tools/widget-bake/Adapter/linux-probe.sh (Linux or macOS), against the real
// SceneEngine sources and the bake's manifest; not part of the repository's test targets.
import Foundation
import SceneEngine
import Testing

@testable import WidgetBakeAdapter

typealias Bank = WidgetBakeBank
typealias Tiers = SceneConstants.Scene.SpiritByTier

private let body = SceneConstants.Scene.Body.self

private func shape(_ tier: Int, cane: Bool = false) -> BodyShape {
    BodyShape(spineCurvature: body.spineCurvature[tier], strideScale: body.strideScale[tier],
              backpackWeight: body.backpackWeight[tier], usesCane: cane)
}

private let spirits: [SlopeTier: Spirit] = [.go: Tiers.go, .steady: Tiers.steady, .care: Tiers.care, .recover: Tiers.recover]

private func parameters(
    slope: SlopeTier = .steady, weather: Weather? = .clear, body: BodyShape = shape(0), posture: Posture = .walking,
    sketch: SketchFlags = [], spirit: Spirit? = nil, figureOpacity: Double = 1, position: Double = 0.62
) -> SceneParameters {
    SceneParameters(
        slopeTier: slope, position: position, projectedPosition: 0.86, weather: weather, body: body,
        spirit: spirit ?? spirits[slope]!, posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: figureOpacity,
        subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
    )
}

private let slopeNames: [SlopeTier: (String, Double, String)] = [
    .go: ("flat", 0, "go"), .steady: ("gentle", 5, "steady"), .care: ("uphill", 11, "care"), .recover: ("steep", 18, "recover"),
]

private func tileBank(_ slope: SlopeTier, tier: Int, cane: Bool = false, scale: Int = 3, kind: Bank.Kind = .walk,
                      fontsOf: String? = nil, ok: Bool = true, uRange: [Double]? = [0, 1], mediumRange: [Double]? = [0, 1]) -> Bank {
    let (name, degrees, spirit) = slopeNames[slope]!
    let key = "b\(tier)" + (cane ? "c" : "")
    let burst = kind == .burst
    let id = "tile-\(burst ? "wave" : "walk")-s\(String(format: "%02d", Int(degrees)))-\(key)-\(scale)x"
    let count = burst ? 60 : 30
    let fonts: [String]? = fontsOf == nil ? (0..<count).map { "F\(id)\($0)-Regular" } : nil
    return Bank(
        id: id, plan: .a, scheme: burst ? .exclusiveOneShot : .exclusiveLoop, kind: kind,
        scene: .init(posture: burst ? "standing" : "walking", slopeTier: name, slopeDegrees: degrees, spirit: spirit,
                     bodyTier: tier, cane: cane, burst: burst ? "wave" : nil),
        families: ["systemSmall", "systemMedium"], scale: scale, frames: burst ? 91 : 30, fontPrefix: "F\(id)", fontsOf: fontsOf,
        fonts: fonts,
        tile: .init(edgePt: 68.33, topLeftFromGroundPointPt: [-34, -66], uRangeInsideWidget: ["systemSmall": uRange, "systemMedium": mediumRange]),
        burst: burst ? .init(name: "wave", holdFrame: 90, windows: 2, pauseAfterSeconds: 3.0167) : nil, ok: ok
    )
}

private func stackBank(_ slope: SlopeTier, tier: Int, sky: String = "clear", edge: Int = 340) -> Bank {
    let (name, degrees, spirit) = slopeNames[slope]!
    let id = "stack-walk-s\(String(format: "%02d", Int(degrees)))-b\(tier)-\(edge)"
    return Bank(
        id: id, plan: .b, scheme: .stackLoop, kind: .walk,
        scene: .init(posture: "walking", slopeTier: name, slopeDegrees: degrees, spirit: spirit, bodyTier: tier, cane: false, sky: sky),
        families: ["systemSmall"], edge: edge, frames: 30, fontPrefix: "S\(id)", fonts: (0..<30).map { "S\(id)\($0)-Regular" }
    )
}

/// A small catalog: the walk at every slope for the young body, the level and the oldest body (with its cane bank sharing the
/// oldest's pictures) at 3x and 2x, the wave at 5° in 2x only, and plan B stacks at 5°.
private let manifest: WidgetBakeManifest = {
    var banks: [Bank] = []
    for slope in SlopeTier.allCases {
        for tier in [0, 2, 4] {
            for scale in [2, 3] {
                banks.append(tileBank(slope, tier: tier, scale: scale))
            }
        }
        for scale in [2, 3] {
            banks.append(tileBank(slope, tier: 4, cane: true, scale: scale, fontsOf: tileBank(slope, tier: 4, scale: scale).id))
        }
    }
    for tier in [0, 2] { banks.append(tileBank(.steady, tier: tier, scale: 2, kind: .burst)) }
    banks.append(stackBank(.steady, tier: 0))
    banks.append(stackBank(.steady, tier: 0, sky: "cloudy"))
    return WidgetBakeManifest(banks: banks)
}()

private func played(_ selection: WidgetBakeSelection) -> (bank: Bank, fonts: Bank, opacity: Double, subs: [WidgetBakeSelection.Substitution])? {
    if case .play(let bank, let fonts, let opacity, let subs) = selection { return (bank, fonts, opacity, subs) }
    return nil
}

// MARK: - Plan A

@Test func walkingOnASmallFullColourWidgetPlaysTheExactTile() throws {
    let result = try #require(played(WidgetBakeAdapter.select(parameters(), environment: .animatable, manifest: manifest)))
    #expect(result.bank.id == "tile-walk-s05-b0-3x")
    #expect(result.fonts == result.bank)
    #expect(result.opacity == 1)
    #expect(result.subs.isEmpty)
}

@Test func everySlopeTierHasItsOwnLoopWithItsOwnSpirit() throws {
    for slope in SlopeTier.allCases {
        let result = try #require(played(WidgetBakeAdapter.select(parameters(slope: slope), environment: .animatable, manifest: manifest)))
        #expect(result.bank.scene.slopeTier == slope.rawValue)
        #expect(result.subs.isEmpty, "\(slope): \(result.subs)")
    }
}

@Test func theScreenScalePicksTheBank() throws {
    var two = WidgetBakeEnvironment.animatable
    two.displayScale = 2
    let result = try #require(played(WidgetBakeAdapter.select(parameters(), environment: two, manifest: manifest)))
    #expect(result.bank.id == "tile-walk-s05-b0-2x")
    #expect(result.subs.isEmpty)
}

@Test func systemMediumPlaysTheSameTile() throws {
    var medium = WidgetBakeEnvironment.animatable
    medium.family = .systemMedium
    let result = try #require(played(WidgetBakeAdapter.select(parameters(), environment: medium, manifest: manifest)))
    #expect(result.bank.id == "tile-walk-s05-b0-3x")
}

@Test func theEnvironmentBlocksMotionFirst() {
    let cases: [(WritableKeyPath<WidgetBakeEnvironment, Bool>, Bool, String)] = [
        (\.reduceMotion, true, "reduceMotion"), (\.luminanceReduced, true, "luminanceReduced"),
        (\.fullColor, false, "nonFullColorRendering"), (\.containerBackground, false, "containerBackgroundRemoved"),
        (\.lowPowerMode, true, "lowPowerMode"), (\.fontsRegistered, false, "fontsMissing"),
    ]
    for (path, value, reason) in cases {
        var environment = WidgetBakeEnvironment.animatable
        environment[keyPath: path] = value
        // Even a sketch state or a non-walking posture reports the environment first.
        #expect(WidgetBakeAdapter.select(parameters(posture: .reading, sketch: .dashedGround), environment: environment, manifest: manifest)
            == .still(.environment(reason)))
    }
}

@Test func otherFamiliesGetTheStill() {
    var environment = WidgetBakeEnvironment.animatable
    environment.family = .other
    #expect(WidgetBakeAdapter.select(parameters(), environment: environment, manifest: manifest) == .still(.environment("family")))
}

@Test func sketchStatesStayStill() {
    for flag in [SketchFlags.figureSketch, .dashedGround] {
        #expect(WidgetBakeAdapter.select(parameters(sketch: flag), environment: .animatable, manifest: manifest)
            == .still(.sketch(flag.rawValue)))
    }
}

@Test func anEmptySkyStillWalksInPlanA() throws {
    // Plan A draws the sky live: an empty sky is the backdrop's business, not the tile's.
    let result = try #require(played(WidgetBakeAdapter.select(parameters(weather: nil, sketch: .emptySky), environment: .animatable,
                                                              manifest: manifest)))
    #expect(result.bank.id == "tile-walk-s05-b0-3x")
}

@Test func postureWithoutALoopStaysStill() {
    for posture in [Posture.standing, .reading, .resting, .running] {
        #expect(WidgetBakeAdapter.select(parameters(posture: posture), environment: .animatable, manifest: manifest)
            == .still(.postureHasNoLoop(posture)))
    }
}

@Test func aTranslucentFigureFadesItsTileInPlanA() throws {
    let result = try #require(played(WidgetBakeAdapter.select(parameters(figureOpacity: 0.8), environment: .animatable, manifest: manifest)))
    #expect(result.opacity == 0.8)
    #expect(result.subs.isEmpty)
}

@Test func aBodyBetweenTiersIsRoundedAndReported() throws {
    let between = BodyShape(spineCurvature: 0.12, strideScale: 1.02, backpackWeight: 0.6, usesCane: false)
    let result = try #require(played(WidgetBakeAdapter.select(parameters(body: between), environment: .animatable, manifest: manifest)))
    #expect(result.bank.scene.bodyTier == 2)
    #expect(result.subs == [.body(requestedSpineCurvature: 0.12, shownTier: 2)])
}

@Test func aLockedBodyUsesTheLevelTierSilently() throws {
    let result = try #require(played(WidgetBakeAdapter.select(parameters(body: shape(0), sketch: .lockedBody), environment: .animatable,
                                                              manifest: manifest)))
    #expect(result.bank.scene.bodyTier == 2)
    #expect(result.subs.isEmpty)
}

@Test func aMissingBodyTierIsTheStillNotAnotherBody() {
    // Tier 1 has no bank in this catalog: never the young or the level body instead.
    #expect(WidgetBakeAdapter.select(parameters(body: shape(1)), environment: .animatable, manifest: manifest)
        == .still(.noBank("A walk gentle body 1")))
}

@Test func theCaneKeyPlaysTheOldestBodysFonts() throws {
    let result = try #require(played(WidgetBakeAdapter.select(parameters(slope: .recover, body: shape(4, cane: true)), environment: .animatable,
                                                              manifest: manifest)))
    #expect(result.bank.id == "tile-walk-s18-b4c-3x")
    #expect(result.fonts.id == "tile-walk-s18-b4-3x")
    #expect(result.subs.isEmpty)
}

@Test func aCaneWithoutItsBankIsTheStill() {
    // A cane on tier 3 (possible inside the cane's hysteresis) has no bank: the still, not the uncaned figure.
    #expect(WidgetBakeAdapter.select(parameters(body: shape(3, cane: true)), environment: .animatable, manifest: manifest)
        == .still(.noBank("A walk gentle body 3 cane")))
}

@Test func aSpiritThatIsNotTheSlopesIsReported() throws {
    // After LP4 slope and spirit can differ: 18° with Go's spirit shows the steep loop (Recover's pose), and says so.
    let result = try #require(played(WidgetBakeAdapter.select(parameters(slope: .recover, spirit: Tiers.go), environment: .animatable,
                                                              manifest: manifest)))
    #expect(result.bank.scene.slopeTier == "steep")
    #expect(result.subs == [.spirit(requested: "go", shown: "recover")])
}

@Test func aSpiritOutsideTheFourTiersIsAlwaysReported() throws {
    let neutral = Spirit(eyeBrightness: 0.7, headPitchDegrees: 0, footLift: 0.7, cadenceScale: 1)
    let result = try #require(played(WidgetBakeAdapter.select(parameters(spirit: neutral), environment: .animatable, manifest: manifest)))
    #expect(result.subs == [.spirit(requested: nil, shown: "steady")])
}

@Test func aPositionWhereTheSweepLeavesTheWidgetIsTheStill() {
    let narrow = WidgetBakeManifest(banks: [tileBank(.recover, tier: 0, uRange: [0, 1], mediumRange: [0, 0.96])])
    var medium = WidgetBakeEnvironment.animatable
    medium.family = .systemMedium
    #expect(WidgetBakeAdapter.select(parameters(slope: .recover, position: 0.99), environment: medium, manifest: narrow)
        == .still(.outsideWidget(0.99)))
    #expect(played(WidgetBakeAdapter.select(parameters(slope: .recover, position: 0.95), environment: medium, manifest: narrow)) != nil)
    #expect(played(WidgetBakeAdapter.select(parameters(slope: .recover, position: 0.99), environment: .animatable, manifest: narrow)) != nil)
}

@Test func aBankThatFailedItsChecksIsNeverPlayed() {
    let failed = WidgetBakeManifest(banks: [tileBank(.steady, tier: 0, ok: false)])
    #expect(WidgetBakeAdapter.select(parameters(), environment: .animatable, manifest: failed) == .still(.noBank("A walk gentle body 0")))
}

@Test func anAliasMustPointAtABankWithFonts() {
    let broken = WidgetBakeManifest(banks: [tileBank(.steady, tier: 4, cane: true, fontsOf: "tile-walk-s05-b9-3x")])
    #expect(WidgetBakeAdapter.select(parameters(body: shape(4, cane: true)), environment: .animatable, manifest: broken)
        == .still(.noBank("A walk gentle body 4 cane (fonts)")))
}

@Test func catalogOrderNeverDecides() {
    let shuffled = WidgetBakeManifest(banks: manifest.banks.reversed())
    for slope in SlopeTier.allCases {
        for tier in [0, 2, 4] {
            for scale in [2.0, 3.0] {
                var environment = WidgetBakeEnvironment.animatable
                environment.displayScale = scale
                let p = parameters(slope: slope, body: shape(tier))
                #expect(WidgetBakeAdapter.select(p, environment: environment, manifest: manifest)
                    == WidgetBakeAdapter.select(p, environment: environment, manifest: shuffled))
            }
        }
    }
}

@Test func anUnknownManifestIsNeverRead() {
    let future = WidgetBakeManifest(version: WidgetBakeManifest.version + 1, banks: manifest.banks)
    #expect(WidgetBakeAdapter.select(parameters(), environment: .animatable, manifest: future) == .still(.manifestUnreadable))
}

// MARK: - Bursts

@Test func aTapWavesAtTheBodysOwnBurst() throws {
    var two = WidgetBakeEnvironment.animatable
    two.displayScale = 2
    let result = try #require(played(WidgetBakeAdapter.select(parameters(posture: .standing, spirit: Tiers.steady), request: .burst("wave"),
                                                              environment: two, manifest: manifest)))
    #expect(result.bank.id == "tile-wave-s05-b0-2x")
    #expect(result.bank.scheme == .exclusiveOneShot)
    #expect(result.subs.isEmpty)
}

@Test func aWaveOnA3xScreenIsThe2xBurstReported() throws {
    let result = try #require(played(WidgetBakeAdapter.select(parameters(posture: .standing), request: .burst("wave"),
                                                              environment: .animatable, manifest: manifest)))
    #expect(result.bank.id == "tile-wave-s05-b0-2x")
    #expect(result.subs == [.scale(requested: 3, shown: 2)])
}

@Test func aWaveWhileWalkingSaysItsEndsAreTheStand() throws {
    var two = WidgetBakeEnvironment.animatable
    two.displayScale = 2
    let result = try #require(played(WidgetBakeAdapter.select(parameters(), request: .burst("wave"), environment: two, manifest: manifest)))
    #expect(result.subs == [.posture(requested: .walking, shown: "standing")])
}

@Test func aWaveNeedsItsSlopeAndAnUprightFigure() {
    #expect(WidgetBakeAdapter.select(parameters(slope: .recover, posture: .standing), request: .burst("wave"), environment: .animatable,
                                     manifest: manifest) == .still(.noBank("A wave steep body 0")))
    #expect(WidgetBakeAdapter.select(parameters(posture: .reading), request: .burst("wave"), environment: .animatable, manifest: manifest)
        == .still(.postureHasNoLoop(.reading)))
    #expect(WidgetBakeAdapter.select(parameters(posture: .standing), request: .burst("nod"), environment: .animatable, manifest: manifest)
        == .still(.noBank("A nod gentle body 0")))
}

// MARK: - Plan B

@Test func planBPlaysTheStackOfTheSameSkyAndReportsThePosition() throws {
    var b = WidgetBakeEnvironment.animatable
    b.plan = .b
    let result = try #require(played(WidgetBakeAdapter.select(parameters(weather: .cloudy, position: 0.4), environment: b, manifest: manifest)))
    #expect(result.bank.id == "stack-walk-s05-b0-340")
    #expect(result.bank.scene.sky == "cloudy")
    #expect(result.subs == [.position(requested: 0.4, shown: 0.62)])
    #expect(WidgetBakeAdapter.select(parameters(weather: .rain), environment: b, manifest: manifest)
        == .still(.noBank("B walk gentle body 0 rain")))
    #expect(WidgetBakeAdapter.select(parameters(weather: .clear, sketch: .emptySky), environment: b, manifest: manifest)
        == .still(.noBank("B walk gentle body 0 empty")))
}

@Test func planBCannotFadeItsFigureOrFillAMediumWidget() {
    var b = WidgetBakeEnvironment.animatable
    b.plan = .b
    #expect(WidgetBakeAdapter.select(parameters(figureOpacity: 0.85), environment: b, manifest: manifest) == .still(.translucentFigure(0.85)))
    // NaN is no opacity at all: still (NaN compares unequal to itself, so match the case).
    if case .still(.translucentFigure(let value)) = WidgetBakeAdapter.select(parameters(figureOpacity: .nan), environment: b, manifest: manifest) {
        #expect(value.isNaN)
    } else {
        Issue.record("a NaN opacity played")
    }
    b.family = .systemMedium
    #expect(WidgetBakeAdapter.select(parameters(), environment: b, manifest: manifest) == .still(.environment("family")))
}

// MARK: - Timing and placement

@Test func lanesUseTheirFontsAndOpenFor1Over30Second() throws {
    let walk = tileBank(.steady, tier: 0)
    #expect(walk.font(forLane: 0) == walk.font(forLane: 30))
    #expect(walk.font(forLane: 59) == walk.fonts?[29])
    let wave = tileBank(.steady, tier: 0, scale: 2, kind: .burst)
    #expect(wave.font(forLane: 59) == wave.fonts?[59])
    #expect(walk.hasCompleteFonts && wave.hasCompleteFonts)
    // Dates near 2027 resolve to about 10^-7 s (a Double of seconds since 2001).
    let reference = Date(timeIntervalSince1970: 1_800_000_000)
    let lane = WidgetBakeTiming.exclusiveLane(3, reference: reference)
    #expect(abs(lane.opens.timeIntervalSince(reference) - 0.1) < 1e-6)
    #expect(abs(lane.closes.timeIntervalSince(reference) - (4.0 / 30 - 1)) < 1e-6)
    #expect(abs(lane.picture.timeIntervalSince(reference) - 1.1) < 1e-6)
    #expect(WidgetBakeTiming.loopReference(for: Date(timeIntervalSince1970: 1_800_000_037.5)) == Date(timeIntervalSince1970: 1_799_999_940))
    let burst = try #require(wave.burst)
    let times = WidgetBakeTiming.burstTimes(start: reference, burst: burst)
    #expect(times.reference == reference.addingTimeInterval(-60))
    #expect(abs(times.pause.timeIntervalSince(reference) - 3.0167) < 1e-6)
}

@Test func theTileScalesWithTheWidget() {
    let tile = WidgetBakeBank.Tile(edgePt: 68, topLeftFromGroundPointPt: [-34, -66])
    let frame = WidgetBakeTiming.tileFrame(of: tile, groundPoint: (x: 80, y: 120), shortSide: 158)
    #expect(abs(frame.edge - 68 * 158 / 170) < 1e-9)
    #expect(abs(frame.x - (80 - 34 * 158 / 170)) < 1e-9)
    #expect(abs(frame.y - (120 - 66 * 158 / 170)) < 1e-9)
}

// MARK: - The bake's own manifest

/// The manifest bake.sh wrote (WIDGET_BAKE_MANIFEST, set by linux-probe.sh): it decodes, every bank passed its checks, and
/// every scene the plan A catalog covers selects its own bank with nothing substituted.
@Test func theBakedManifestServesEveryCatalogScene() throws {
    guard let path = ProcessInfo.processInfo.environment["WIDGET_BAKE_MANIFEST"] else { return }
    let baked = try JSONDecoder().decode(WidgetBakeManifest.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
    #expect(baked.isReadable)
    #expect(baked.banks.allSatisfy { $0.ok == true })
    #expect(baked.banks.allSatisfy { WidgetBakeAdapter.fontBank(of: $0, in: baked)?.hasCompleteFonts == true })
    var count = 0
    for slope in SlopeTier.allCases {
        for tier in 0..<body.spineCurvature.count {
            for cane in tier == 4 ? [false, true] : [false] {
                for scale in [2.0, 3.0] {
                    var environment = WidgetBakeEnvironment.animatable
                    environment.displayScale = scale
                    let selection = WidgetBakeAdapter.select(parameters(slope: slope, body: shape(tier, cane: cane)), environment: environment,
                                                             manifest: baked)
                    let result = try #require(played(selection), "\(slope) \(tier) \(cane) \(scale): \(selection)")
                    #expect(result.subs.isEmpty, "\(slope) \(tier) \(cane): \(result.subs)")
                    #expect(result.bank.scale == Int(scale))
                    count += 1
                }
            }
        }
    }
    #expect(count == 48)
    // The wave: 6 body keys at 5°, standing.
    for tier in 0..<body.spineCurvature.count {
        let selection = WidgetBakeAdapter.select(parameters(body: shape(tier), posture: .standing), request: .burst("wave"),
                                                 environment: .animatable, manifest: baked)
        #expect(played(selection)?.bank.scene.burst == "wave")
    }
}
